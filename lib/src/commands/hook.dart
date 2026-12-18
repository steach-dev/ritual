import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/verify/verify.dart';

/// The exit code with which a Claude Code or Codex hook refuses, sending stderr back.
const _refuseExitCode = 2;

/// Which agent's hook format an event came in, and so how to answer it.
enum _Dialect {
  /// Claude Code and Codex: refuse with exit code 2 and the reason on stderr.
  claude,

  /// Antigravity: `{"decision": "continue", "reason": …}` on stdout.
  antigravity,

  /// Cursor: `{"followup_message": …}` on stdout.
  cursor,
}

/// What an agent writes to a hook's stdin, as far as Ritual reads it.
typedef _Event = ({
  Directory root,
  String session,
  bool retried,
  _Dialect dialect,
});

_Event? _parse(String input) {
  final Object? event;
  try {
    event = jsonDecode(input);
  } on FormatException {
    return null;
  }
  final (id, cwd, retried, dialect) = switch (event) {
    {'session_id': final String id, 'cwd': final String cwd} => (
      id,
      cwd,
      event['stop_hook_active'] == true,
      _Dialect.claude,
    ),
    {'conversationId': final String id, 'cwd': final String cwd} => (
      id,
      cwd,
      event['continuationActive'] == true,
      _Dialect.antigravity,
    ),
    {
      'conversation_id': final String id,
      'workspace_roots': [final String root, ...],
    } =>
      (
        id,
        root,
        switch (event['loop_count']) {
          final int count => count > 0,
          _ => false,
        },
        _Dialect.cursor,
      ),
    _ => (null, null, false, _Dialect.claude),
  };
  if (id == null || cwd == null || cwd.isEmpty) return null;
  return (
    root: Directory(cwd),
    // The id names a file, so nothing that could leave its folder.
    session: id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_'),
    retried: retried,
    dialect: dialect,
  );
}

/// `ritual hook session-start|stop`: what the agent hooks run (the Claude Code plugin, or the
/// files `ritual init --agent` writes for Codex, Antigravity and Cursor), so that changes made
/// in a session are verified before the agent calls them done. Projects without ritual.yaml are
/// left alone.
class HookCommand extends Command<int> {
  /// [readInput] is stdin by default; [sessions] holds each session's starting commit.
  HookCommand({
    StringSink? out,
    StringSink? err,
    Future<String> Function()? readInput,
    Directory? sessions,
  }) {
    final hook = _Hook(
      out: out ?? stdout,
      err: err ?? stderr,
      readInput: readInput ?? () => utf8.decodeStream(stdin),
      sessions:
          sessions ??
          Directory(pathlib.join(Directory.systemTemp.path, 'ritual_sessions')),
    );
    addSubcommand(_SessionStartCommand(hook));
    addSubcommand(_StopCommand(hook));
  }

  @override
  final name = 'hook';
  @override
  final description = "Run by your coding agent's hooks.";
}

class _Hook {
  _Hook({
    required this.out,
    required this.err,
    required this.readInput,
    required this.sessions,
  });

  final StringSink out;
  final StringSink err;
  final Future<String> Function() readInput;
  final Directory sessions;

  /// The event, when it is for a project that uses Ritual.
  Future<_Event?> event() async {
    final event = _parse(await readInput());
    if (event == null) return null;
    final config = pathlib.join(event.root.path, RitualConfig.fileName);
    return File(config).existsSync() ? event : null;
  }

  File baseFile(_Event event) =>
      File(pathlib.join(sessions.path, event.session));

  Future<int> sessionStart() async {
    final event = await this.event();
    // A resumed or compacted session starts again but keeps its first commit.
    if (event == null || baseFile(event).existsSync()) return 0;
    final head = await Process.run('git', [
      'rev-parse',
      'HEAD',
    ], workingDirectory: event.root.path);
    if (head.exitCode == 0) {
      baseFile(event)
        ..createSync(recursive: true)
        ..writeAsStringSync('${head.stdout}'.trim());
    }
    return 0;
  }

  Future<int> stop() async {
    final event = await this.event();
    if (event == null) return 0;
    final saved = baseFile(event);
    final base = saved.existsSync() ? saved.readAsStringSync() : 'HEAD';
    try {
      final changes = await ChangeSet.fromGit(event.root, base);
      if (!changes.paths.any(_isDart)) return 0;
      final report = await verify(event.root, base: base);
      if (!report.blocked) return 0;
      if (event.retried) {
        _tell(
          event,
          'Ritual is still blocked after a repair. Run `ritual verify`.',
        );
        return 0;
      }
      return _refuse(
        event,
        'Ritual verify failed. Fix the cause; do not delete or weaken tests.\n'
        '${report.toText()}',
      );
    } on ProjectUnavailable catch (error) {
      _tell(event, 'Ritual could not verify: ${error.message}');
    } on ProcessException catch (error) {
      _tell(event, 'Ritual could not verify: ${error.message.trim()}');
    }
    return 0;
  }

  /// Sends [reason] back to the agent so that it keeps working; returns the exit code.
  int _refuse(_Event event, String reason) {
    switch (event.dialect) {
      case _Dialect.claude:
        err.writeln(reason);
        return _refuseExitCode;
      case _Dialect.antigravity:
        out.writeln(jsonEncode({'decision': 'continue', 'reason': reason}));
      case _Dialect.cursor:
        out.writeln(jsonEncode({'followup_message': reason}));
    }
    return 0;
  }

  /// Shows [message] to the user without holding the agent back. Only Claude Code and Codex
  /// have a field for it; the others log stderr.
  void _tell(_Event event, String message) => event.dialect == _Dialect.claude
      ? out.writeln(jsonEncode({'systemMessage': message}))
      : err.writeln(message);
}

bool _isDart(String path) =>
    path.endsWith('.dart') || pathlib.basename(path) == 'pubspec.yaml';

class _SessionStartCommand extends Command<int> {
  _SessionStartCommand(this._hook);

  final _Hook _hook;

  @override
  final name = 'session-start';
  @override
  final description = 'Remember the commit a session starts from.';

  @override
  Future<int> run() => _hook.sessionStart();
}

class _StopCommand extends Command<int> {
  _StopCommand(this._hook);

  final _Hook _hook;

  @override
  final name = 'stop';
  @override
  final description =
      'Verify the session\'s changes before the agent finishes.';

  @override
  Future<int> run() => _hook.stop();
}

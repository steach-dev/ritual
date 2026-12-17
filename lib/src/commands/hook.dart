import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/verify/verify.dart';

/// The exit code with which a Claude Code hook refuses, sending stderr back to Claude.
const _refuseExitCode = 2;

/// What Claude Code writes to a hook's stdin, as far as Ritual reads it.
typedef _Event = ({Directory root, String session, bool retried});

_Event? _parse(String input) {
  final Object? event;
  try {
    event = jsonDecode(input);
  } on FormatException {
    return null;
  }
  if (event case {'session_id': final String id, 'cwd': final String cwd}) {
    return (
      root: Directory(cwd),
      // The id names a file, so nothing that could leave its folder.
      session: id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_'),
      retried: (event as Map)['stop_hook_active'] == true,
    );
  }
  return null;
}

/// `ritual hook session-start|stop`: what the Claude Code plugin runs, so that changes made in a
/// session are verified before Claude calls them done. Projects without ritual.yaml are left
/// alone.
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
  final description = 'Run by the Claude Code plugin.';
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
        _tell('Ritual is still blocked after a repair. Run `ritual verify`.');
        return 0;
      }
      err.writeln(
        'Ritual verify failed. Fix the cause; do not delete or weaken tests.\n'
        '${report.toText()}',
      );
      return _refuseExitCode;
    } on ProjectUnavailable catch (error) {
      _tell('Ritual could not verify: ${error.message}');
    } on ProcessException catch (error) {
      _tell('Ritual could not verify: ${error.message.trim()}');
    }
    return 0;
  }

  /// Shows [message] to the user without holding Claude back.
  void _tell(String message) =>
      out.writeln(jsonEncode({'systemMessage': message}));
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
  final description = 'Verify the session\'s changes before Claude finishes.';

  @override
  Future<int> run() => _hook.stop();
}

import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/skills/skill.dart';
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
  bool aborted,
  _Dialect dialect,
});

/// Saved per-session state: starting git commit and the last verified Dart working-tree hash.
typedef _SessionState = ({String base, String? fingerprint});

_Event? _parse(String input) {
  final Object? event;
  try {
    event = jsonDecode(input);
  } on FormatException {
    return null;
  }
  final parsed = switch (event) {
    {'session_id': final String id, 'cwd': final String cwd} => (
      id: id,
      cwd: cwd,
      retried: event['stop_hook_active'] == true,
      aborted: false,
      dialect: _Dialect.claude,
    ),
    {'conversationId': final String id, 'cwd': final String cwd} => (
      id: id,
      cwd: cwd,
      retried: event['continuationActive'] == true,
      aborted: _antigravityAborted(event['terminationReason']),
      dialect: _Dialect.antigravity,
    ),
    {
      'conversation_id': final String id,
      'workspace_roots': [final String root, ...],
    } =>
      (
        id: id,
        cwd: root,
        retried: switch (event['loop_count']) {
          final int count => count > 0,
          _ => false,
        },
        aborted: switch (event['status']) {
          final String status when status.isNotEmpty && status != 'completed' =>
            true,
          _ => false,
        },
        dialect: _Dialect.cursor,
      ),
    _ => null,
  };
  if (parsed == null || parsed.cwd.isEmpty) return null;
  return (
    root: Directory(parsed.cwd),
    session: parsed.id.replaceAll(RegExp('[^A-Za-z0-9_-]'), '_'),
    retried: parsed.retried,
    aborted: parsed.aborted,
    dialect: parsed.dialect,
  );
}

bool _antigravityAborted(Object? reason) =>
    reason is String && reason.isNotEmpty && reason != 'NO_TOOL_CALL';

/// Walks upward from [start] to find the nearest folder containing `ritual.yaml`.
Directory? _findRitualRoot(Directory start) {
  var current = start.absolute;
  while (true) {
    if (File(pathlib.join(current.path, RitualConfig.fileName)).existsSync()) {
      return current;
    }
    final parent = current.parent;
    if (parent.path == current.path) return null;
    current = parent;
  }
}

/// `ritual hook session-start|stop`: what the agent hooks run so changes made in a session
/// are verified before the agent calls them done. Projects without `ritual.yaml` are left alone.
class HookCommand extends Command<int> {
  /// [readInput] is stdin by default; [sessions] holds each session's state.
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

  /// The event resolved to the nearest ancestor containing `ritual.yaml`.
  Future<_Event?> event() async {
    final raw = _parse(await readInput());
    if (raw == null) return null;
    final root = _findRitualRoot(raw.root);
    if (root == null) return null;
    return (
      root: root,
      session: raw.session,
      retried: raw.retried,
      aborted: raw.aborted,
      dialect: raw.dialect,
    );
  }

  File stateFile(_Event event) =>
      File(pathlib.join(sessions.path, event.session));

  _SessionState? readState(File file) {
    if (!file.existsSync()) return null;
    final text = file.readAsStringSync().trim();
    if (text.isEmpty) return null;
    try {
      final decoded = jsonDecode(text);
      if (decoded case {'base': final String base}) {
        return (
          base: base,
          fingerprint: decoded['fingerprint'] is String
              ? decoded['fingerprint'] as String
              : null,
        );
      }
    } on FormatException {
      // Legacy plain-SHA session file.
    }
    return (base: text, fingerprint: null);
  }

  void writeState(File file, _SessionState state) => file
    ..createSync(recursive: true)
    ..writeAsStringSync(
      jsonEncode({'base': state.base, 'fingerprint': state.fingerprint}),
    );

  Future<int> sessionStart() async {
    final event = await this.event();
    if (event == null) return 0;
    final file = stateFile(event);
    // A resumed or compacted session keeps its first commit, while refreshing its fingerprint.
    final existing = readState(file);
    final base = existing?.base ?? await _gitHead(event.root);
    if (base != null) {
      writeState(file, (
        base: base,
        fingerprint: await _dartFingerprint(event.root),
      ));
    }
    await _injectSessionContext(event);
    return 0;
  }

  Future<void> _injectSessionContext(_Event event) async {
    final String reminder;
    try {
      final project = openProject(event.root);
      final matched = await skillsForProject(project);
      final skillNames = [for (final skill in matched) skill.name].join(', ');
      reminder =
          'Ritual is active in this project (ritual.yaml). Before editing Dart/Flutter '
          'code, call ritual_conventions and ritual_skills'
          '${skillNames.isEmpty ? '' : ' (matching: $skillNames)'}, '
          'check ritual_similar before creating new widgets/classes, and verify with '
          'ritual_verify before finishing.';
    } on ProjectUnavailable {
      return;
    }
    switch (event.dialect) {
      case _Dialect.claude:
        out.writeln(
          jsonEncode({
            'hookSpecificOutput': {
              'hookEventName': 'SessionStart',
              'additionalContext': reminder,
            },
          }),
        );
      case _Dialect.antigravity:
        out.writeln(
          jsonEncode({
            'injectSteps': [
              {
                'systemMessage': {'systemMessage': reminder},
              },
            ],
          }),
        );
      case _Dialect.cursor:
        // Cursor does not consume SessionStart context injection on stdout.
        break;
    }
  }

  Future<int> stop() async {
    final event = await this.event();
    if (event == null || event.aborted) return 0;
    final file = stateFile(event);
    final saved = readState(file);
    final base = saved?.base ?? 'HEAD';
    final currentFingerprint = await _dartFingerprint(event.root);
    // Skip read-only Q&A turns where no Dart/pubspec state changed since session-start/last stop.
    if (!event.retried &&
        saved?.fingerprint != null &&
        currentFingerprint != null &&
        saved!.fingerprint == currentFingerprint) {
      return 0;
    }
    if (currentFingerprint != null) {
      writeState(file, (base: base, fingerprint: currentFingerprint));
    }
    try {
      final changes = await ChangeSet.fromGit(event.root, base);
      if (!changes.paths.any(_isDart)) return 0;
      final report = await verify(
        event.root,
        options: VerifyOptions(base: base, affected: true),
      );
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

Future<String?> _gitHead(Directory root) async {
  try {
    final result = await Process.run('git', [
      'rev-parse',
      'HEAD',
    ], workingDirectory: root.path);
    return result.exitCode == 0 ? '${result.stdout}'.trim() : null;
  } on ProcessException {
    return null;
  }
}

/// A fast hash of HEAD + working-tree Dart/pubspec state (including untracked `.dart` files).
Future<String?> _dartFingerprint(Directory root) async {
  try {
    final head = await _gitHead(root);
    if (head == null) return null;
    final status = await Process.run('git', [
      '-c', 'core.quotePath=false', //
      'status', '--porcelain', '--untracked-files=all',
    ], workingDirectory: root.path);
    if (status.exitCode != 0) return null;
    final buffer = StringBuffer(head)..writeln();
    for (final line in '${status.stdout}'.split('\n')) {
      if (line.length < 4) continue;
      final path = line.substring(3).trim();
      if (!_isDart(path)) continue;
      final file = File(pathlib.join(root.path, path));
      final body = file.existsSync() ? file.readAsStringSync() : '<deleted>';
      buffer.writeln('$line:${contentHash(body)}');
    }
    return contentHash('$buffer');
  } on ProcessException {
    return null;
  } on FileSystemException {
    return null;
  }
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

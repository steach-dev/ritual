import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/intake/intake.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:ritual_cli/src/version.dart';

const _hookTimeoutSeconds = 600;
const _codexTable = '[mcp_servers.ritual]';
const _stopMarker = 'ritual hook stop';
final _managedMarker = RegExp(r'\n<!-- ritual-managed: ([0-9a-f]+) -->\s*$');

/// Always-on workflow rule bundled into agent plugins and optional `AGENTS.md` sections.
const ritualWorkflowRule = '''
This project can be verified with Ritual (`ritual.yaml`, `ritual mcp`).
- Before changing Dart or Flutter code, call `ritual_conventions` and `ritual_skills` (or `ritual_context`) so you follow this project's layers, design system, and framework idioms.
- Before creating a new class or widget, call `ritual_similar` and reuse what already exists.
- Never hand-edit generated files (`*.g.dart`, `*.freezed.dart`, etc.).
- Before reporting a Dart or Flutter change as done, call `ritual_verify` (or run `ritual verify`). Pass `base` if you committed during the task. Run `ritual verify --fix` for formatting or `dart fix` issues.
- Fix the root cause of failures; never delete or weaken a test to get past a gate.
- Do not run `ritual run` or `ritual task new --agent` unless the user explicitly asks: they launch separate agent sessions.
''';

/// The coding agents Ritual sets up, globally (`ritual setup`) or per project (`ritual init --agent`).
enum Agent {
  claude(
    'claude',
    'Claude Code',
    skills: '.claude/skills',
    mcp: '.mcp.json',
    hooks: '.claude/settings.json',
  ),
  antigravity(
    'antigravity',
    'Antigravity',
    skills: '.agents/plugins/ritual/skills',
    mcp: '.agents/plugins/ritual/mcp_config.json',
    hooks: '.agents/plugins/ritual/hooks.json',
  ),
  codex(
    'codex',
    'Codex',
    skills: '.agents/skills',
    mcp: '.codex/config.toml',
    hooks: '.codex/hooks.json',
  ),
  cursor(
    'cursor',
    'Cursor',
    skills: '.agents/skills',
    mcp: '.cursor/mcp.json',
    hooks: '.cursor/hooks.json',
  );

  const Agent(
    this.id,
    this.label, {
    required this.skills,
    required this.mcp,
    required this.hooks,
  });

  final String id;
  final String label;
  final String skills;
  final String mcp;
  final String hooks;
}

/// What setting up one file did.
enum SetupOutcome {
  written,
  updated,
  present,

  /// The file exists but is not a JSON object, so it was left alone.
  unreadable,
}

/// One file that [setUpAgent] or [setUpGlobalAgent] considered.
typedef SetupStep = ({String path, SetupOutcome outcome});

/// Builds a shell hook command that exits 0 cleanly when `ritual` is not installed.
String guardedHookCommand(
  String subcommand, {
  String? executable,
  bool? windows,
}) {
  if (windows ?? Platform.isWindows) {
    if (executable != null && executable.isNotEmpty) {
      final safe = executable.replaceAll('"', '');
      return 'if exist "$safe" ("$safe" hook $subcommand) '
          'else (where ritual >nul 2>nul && ritual hook $subcommand || exit /b 0)';
    }
    return 'where ritual >nul 2>nul && ritual hook $subcommand || exit /b 0';
  }
  if (executable != null && executable.isNotEmpty) {
    final quoted = _shellQuote(executable);
    return 'if [ -x $quoted ]; then $quoted hook $subcommand; '
        'elif command -v ritual >/dev/null 2>&1; then ritual hook $subcommand; fi';
  }
  return 'if command -v ritual >/dev/null 2>&1; then ritual hook $subcommand; '
      'elif [ -x "\$HOME/.pub-cache/bin/ritual" ]; '
      'then "\$HOME/.pub-cache/bin/ritual" hook $subcommand; fi';
}

/// Resolves an executable path for `ritual` on this machine, checking PATH and pub-cache bin.
String? resolveRitualExecutable({Directory? home, bool? windows}) {
  final isWindows = windows ?? Platform.isWindows;
  try {
    final result = Process.runSync(isWindows ? 'where' : 'which', ['ritual']);
    if (result.exitCode == 0) {
      final resolved = const LineSplitter()
          .convert('${result.stdout}')
          .map((line) => line.trim())
          .where((line) => line.isNotEmpty)
          .firstOrNull;
      if (resolved != null) return resolved;
    }
  } on ProcessException {
    // Fall through to pub-cache probe.
  }
  final homePath = home?.path ?? userHomePath();
  for (final candidate in _pubCacheCandidates(homePath, isWindows: isWindows)) {
    if (File(candidate).existsSync()) return candidate;
  }
  return null;
}

List<String> _pubCacheCandidates(String? homePath, {required bool isWindows}) {
  if (!isWindows) {
    return [
      if (homePath != null && homePath.isNotEmpty)
        pathlib.join(homePath, '.pub-cache', 'bin', 'ritual'),
    ];
  }
  return [
    if (Platform.environment['LOCALAPPDATA'] case final local?
        when local.isNotEmpty)
      pathlib.join(local, 'Pub', 'Cache', 'bin', 'ritual.bat'),
    if (Platform.environment['APPDATA'] case final roaming?
        when roaming.isNotEmpty)
      pathlib.join(roaming, 'Pub', 'Cache', 'bin', 'ritual.bat'),
    if (homePath != null && homePath.isNotEmpty)
      pathlib.join(homePath, '.pub-cache', 'bin', 'ritual.bat'),
  ];
}

/// Sets up [agent] inside project [root]: skills, MCP server, and stop/session-start hooks.
/// Existing user files are preserved and merged; existing user-edited skills are kept unless [force].
List<SetupStep> setUpAgent(
  Directory root,
  Agent agent,
  AgentSkills skills, {
  bool force = false,
}) => switch (agent) {
  Agent.antigravity => _setUpAntigravityPlugin(
    root,
    '.agents/plugins/ritual',
    skills,
    force: force,
  ),
  _ => _setUpStandard(root, agent, skills, force: force),
};

/// Sets up [agent] globally under [home] (one-time machine install).
/// Resolves [ritualExecutable] into MCP/hook configs so macOS GUI apps find `ritual`.
List<SetupStep> setUpGlobalAgent(
  Directory home,
  Agent agent,
  AgentSkills skills, {
  String? ritualExecutable,
  bool force = false,
}) => switch (agent) {
  Agent.antigravity => _setUpAntigravityPlugin(
    home,
    '.gemini/config/plugins/ritual',
    skills,
    executable: ritualExecutable,
    force: force,
  ),
  Agent.claude => [
    ..._writeSkills(home, agent.skills, skills, force: force),
    _mergeHooksFile(
      home,
      agent.hooks,
      _hooksConfig(agent, executable: ritualExecutable),
      force: force,
    ),
  ],
  _ => _setUpStandard(
    home,
    agent,
    skills,
    executable: ritualExecutable,
    force: force,
  ),
};

List<SetupStep> _setUpAntigravityPlugin(
  Directory base,
  String pluginDir,
  AgentSkills skills, {
  String? executable,
  required bool force,
}) {
  final mcpCommand = executable ?? 'ritual';
  return [
    (
      path: '$pluginDir/plugin.json',
      outcome: _writeJsonObject(
        _file(base, '$pluginDir/plugin.json'),
        _antigravityManifest(),
        force: force,
      ),
    ),
    (
      path: '$pluginDir/mcp_config.json',
      outcome: _writeJsonObject(_file(base, '$pluginDir/mcp_config.json'), {
        'mcpServers': {
          'ritual': {
            'command': mcpCommand,
            'args': ['mcp'],
          },
        },
      }, force: force),
    ),
    (
      path: '$pluginDir/hooks.json',
      outcome: _writeJsonObject(
        _file(base, '$pluginDir/hooks.json'),
        _hooksConfig(Agent.antigravity, executable: executable),
        force: force,
      ),
    ),
    (
      path: '$pluginDir/rules/AGENTS.md',
      outcome: _writeManagedText(
        _file(base, '$pluginDir/rules/AGENTS.md'),
        '# Ritual\n\n$ritualWorkflowRule',
        force: force,
      ),
    ),
    ..._writeSkills(base, '$pluginDir/skills', skills, force: force),
  ];
}

List<SetupStep> _setUpStandard(
  Directory base,
  Agent agent,
  AgentSkills skills, {
  String? executable,
  required bool force,
}) {
  final mcpCommand = executable ?? 'ritual';
  final mcpEntry = {
    if (agent == Agent.cursor) 'type': 'stdio',
    'command': mcpCommand,
    'args': ['mcp'],
  };
  return [
    ..._writeSkills(base, agent.skills, skills, force: force),
    (
      path: agent.mcp,
      outcome: agent == Agent.codex
          ? _addCodexServer(_file(base, agent.mcp), command: mcpCommand)
          : _merge(_file(base, agent.mcp), {
              'mcpServers': {'ritual': mcpEntry},
            }, present: (config) => !force && _hasMcpServer(config)),
    ),
    _mergeHooksFile(
      base,
      agent.hooks,
      _hooksConfig(agent, executable: executable),
      force: force,
    ),
  ];
}

List<SetupStep> _writeSkills(
  Directory base,
  String dir,
  AgentSkills skills, {
  required bool force,
}) => [
  (
    path: '$dir/$intakeSkillName/SKILL.md',
    outcome: _writeManagedText(
      _file(base, '$dir/$intakeSkillName/SKILL.md'),
      skills.intake,
      force: force,
    ),
  ),
  (
    path: '$dir/$verifySkillName/SKILL.md',
    outcome: _writeManagedText(
      _file(base, '$dir/$verifySkillName/SKILL.md'),
      skills.verify,
      force: force,
    ),
  ),
];

SetupStep _mergeHooksFile(
  Directory base,
  String path,
  Map<String, Object?> hooks, {
  required bool force,
}) => (
  path: path,
  outcome: _merge(
    _file(base, path),
    hooks,
    present: (config) => jsonEncode(config).contains(_stopMarker),
  ),
);

Map<String, Object?> _antigravityManifest() => {
  'name': 'ritual',
  'displayName': 'Ritual',
  'description':
      'Dart and Flutter code intelligence, skills, and deterministic verification gates.',
  'version': ritualVersion,
  'homepage': 'https://ritual.steach.dev',
  'repository': 'https://github.com/steach-dev/ritual',
  'suggestedPrompts': [
    'Verify my current Dart or Flutter changes with Ritual',
    'Check project conventions and existing widgets before implementing a feature',
    'Write a Ritual task contract for a new feature',
  ],
};

Map<String, Object?> _hooksConfig(Agent agent, {String? executable}) {
  final start = guardedHookCommand('session-start', executable: executable);
  final stop = guardedHookCommand('stop', executable: executable);
  return switch (agent) {
    Agent.claude || Agent.codex => {
      'hooks': {
        'SessionStart': [_wrapped(start)],
        'Stop': [_wrapped(stop, timeout: _hookTimeoutSeconds)],
      },
    },
    Agent.antigravity => {
      'ritual': {
        'SessionStart': [_command(start)],
        'Stop': [_command(stop, timeout: _hookTimeoutSeconds)],
      },
    },
    Agent.cursor => {
      'version': 1,
      'hooks': {
        'sessionStart': [
          {'command': start},
        ],
        'stop': [
          {'command': stop, 'loop_limit': 1, 'timeout': _hookTimeoutSeconds},
        ],
      },
    },
  };
}

Map<String, Object?> _command(String command, {int? timeout}) => {
  'type': 'command',
  'command': command,
  'timeout': ?timeout,
};

Map<String, Object?> _wrapped(String command, {int? timeout}) => {
  'hooks': [_command(command, timeout: timeout)],
};

bool _hasMcpServer(Map<String, Object?> config) =>
    switch (config['mcpServers']) {
      final Map<String, Object?> servers => servers.containsKey('ritual'),
      _ => false,
    };

File _file(Directory root, String path) =>
    File(pathlib.joinAll([root.path, ...path.split('/')]));

SetupOutcome _writeManagedText(
  File file,
  String content, {
  required bool force,
}) {
  final stamped = _stampManaged(content);
  if (file.existsSync()) {
    final existing = file.readAsStringSync();
    if (existing == stamped) return SetupOutcome.present;
    if (force || _isUnmodifiedManaged(existing)) {
      file.writeAsStringSync(stamped);
      return SetupOutcome.updated;
    }
    return SetupOutcome.present;
  }
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(stamped);
  return SetupOutcome.written;
}

String _stampManaged(String content) {
  final trimmed = content.trimRight();
  return '$trimmed\n\n<!-- ritual-managed: ${contentHash(trimmed)} -->\n';
}

bool _isUnmodifiedManaged(String existing) {
  final match = _managedMarker.firstMatch(existing);
  if (match == null) return false;
  final body = existing.substring(0, match.start).trimRight();
  return contentHash(body) == match.group(1);
}

SetupOutcome _writeText(File file, String content, {required bool force}) {
  if (file.existsSync()) {
    if (!force || file.readAsStringSync() == content) {
      return SetupOutcome.present;
    }
    file.writeAsStringSync(content);
    return SetupOutcome.updated;
  }
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
  return SetupOutcome.written;
}

SetupOutcome _writeJsonObject(
  File file,
  Map<String, Object?> data, {
  required bool force,
}) => _writeText(
  file,
  '${const JsonEncoder.withIndent('  ').convert(data)}\n',
  force: force,
);

/// Adds [addition] to the JSON object in [file] unless [present] says it is already there.
SetupOutcome _merge(
  File file,
  Map<String, Object?> addition, {
  required bool Function(Map<String, Object?> config) present,
}) {
  final existed = file.existsSync();
  final Object? config;
  try {
    config = existed
        ? jsonDecode(file.readAsStringSync())
        : <String, Object?>{};
  } on FormatException {
    return SetupOutcome.unreadable;
  }
  if (config is! Map<String, Object?>) return SetupOutcome.unreadable;
  if (present(config)) return SetupOutcome.present;
  final merged = mergeJson(config, addition);
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(merged)}\n',
    );
  return existed ? SetupOutcome.updated : SetupOutcome.written;
}

/// [base] with [addition] merged in: objects merge key by key, lists are appended to, and any
/// other value already in [base] wins.
Map<String, Object?> mergeJson(
  Map<String, Object?> base,
  Map<String, Object?> addition,
) => {
  ...base,
  for (final MapEntry(:key, :value) in addition.entries)
    key: switch ((base[key], value)) {
      (null, _) => value,
      (final Map<String, Object?> existing, final Map<String, Object?> added) =>
        mergeJson(existing, added),
      (final List<Object?> existing, final List<Object?> added) => [
        ...existing,
        ...added,
      ],
      (final existing, _) => existing,
    },
};

/// Codex's config is TOML: the `ritual` table is appended unless the file has one.
SetupOutcome _addCodexServer(File file, {required String command}) {
  final content = file.existsSync() ? file.readAsStringSync() : '';
  if (content.contains(_codexTable)) return SetupOutcome.present;
  final separator = content.isEmpty || content.endsWith('\n') ? '' : '\n';
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '$content$separator${content.isEmpty ? '' : '\n'}'
      '$_codexTable\ncommand = ${jsonEncode(command)}\nargs = ["mcp"]\n',
    );
  return SetupOutcome.written;
}

String _shellQuote(String value) => "'${value.replaceAll("'", "'\\''")}'";

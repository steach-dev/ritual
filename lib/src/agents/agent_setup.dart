import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/intake/intake.dart';

const _sessionStart = 'ritual hook session-start';
const _stop = 'ritual hook stop';

/// The coding agents `ritual init --agent` sets up: where each reads skills, MCP servers and
/// hooks in a project. [id] is the command-line value.
enum Agent {
  claude(
    'claude',
    'Claude Code',
    skills: '.claude/skills',
    mcp: '.mcp.json',
    // Claude Code gets its hooks from the Ritual plugin.
    hooks: null,
  ),
  codex(
    'codex',
    'Codex',
    skills: '.agents/skills',
    mcp: '.codex/config.toml',
    hooks: '.codex/hooks.json',
  ),
  antigravity(
    'antigravity',
    'Antigravity',
    skills: '.agents/skills',
    mcp: '.agents/mcp_config.json',
    hooks: '.agents/hooks.json',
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
  final String? hooks;

  /// The `ritual` MCP server entry, in this agent's JSON format.
  Map<String, Object?> get _mcpEntry => {
    if (this == cursor) 'type': 'stdio',
    'command': 'ritual',
    'args': ['mcp'],
  };

  /// Hooks that verify the session's changes when the agent stops, in this agent's format.
  Map<String, Object?> get _hooks => switch (this) {
    claude => const {},
    codex => {
      'hooks': {
        'SessionStart': [_wrapped(_sessionStart)],
        'Stop': [_wrapped(_stop)],
      },
    },
    antigravity => {
      'ritual': {
        'SessionStart': [_command(_sessionStart)],
        // Antigravity waits 30 seconds by default; a full verify takes longer.
        'Stop': [
          {..._command(_stop), 'timeout': 600},
        ],
      },
    },
    cursor => {
      'version': 1,
      'hooks': {
        'sessionStart': [
          {'command': _sessionStart},
        ],
        // One follow-up per stop: a second failure goes to the user, not back to the agent.
        'stop': [
          {'command': _stop, 'loop_limit': 1},
        ],
      },
    },
  };
}

Map<String, Object?> _command(String command) => {
  'type': 'command',
  'command': command,
};

Map<String, Object?> _wrapped(String command) => {
  'hooks': [_command(command)],
};

/// What setting up one file did.
enum SetupOutcome {
  written,
  present,

  /// The file exists but is not a JSON object, so it was left alone.
  unreadable,
}

/// One file that [setUpAgent] considered.
typedef SetupStep = ({String path, SetupOutcome outcome});

/// Gives [agent] the ritual-intake [skill], the `ritual` MCP server, and the hooks that verify
/// a session before it ends. Existing files are kept: they only gain what is missing.
List<SetupStep> setUpAgent(Directory root, Agent agent, String skill) {
  final skillPath = '${agent.skills}/$intakeSkillName/SKILL.md';
  final hooks = agent.hooks;
  return [
    (path: skillPath, outcome: _writeOnce(_file(root, skillPath), skill)),
    (
      path: agent.mcp,
      outcome: agent == Agent.codex
          ? _addCodexServer(_file(root, agent.mcp))
          : _merge(
              _file(root, agent.mcp),
              {
                'mcpServers': {'ritual': agent._mcpEntry},
              },
              present: (config) => switch (config['mcpServers']) {
                final Map<String, Object?> servers => servers.containsKey(
                  'ritual',
                ),
                _ => false,
              },
            ),
    ),
    if (hooks != null)
      (
        path: hooks,
        outcome: _merge(
          _file(root, hooks),
          agent._hooks,
          present: (config) => jsonEncode(config).contains(_stop),
        ),
      ),
  ];
}

File _file(Directory root, String path) =>
    File(pathlib.joinAll([root.path, ...path.split('/')]));

SetupOutcome _writeOnce(File file, String content) {
  if (file.existsSync()) return SetupOutcome.present;
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(content);
  return SetupOutcome.written;
}

/// Adds [addition] to the JSON object in [file] unless [present] says it is already there.
SetupOutcome _merge(
  File file,
  Map<String, Object?> addition, {
  required bool Function(Map<String, Object?> config) present,
}) {
  final Object? config;
  try {
    config = file.existsSync()
        ? jsonDecode(file.readAsStringSync())
        : <String, Object?>{};
  } on FormatException {
    return SetupOutcome.unreadable;
  }
  if (config is! Map<String, Object?>) return SetupOutcome.unreadable;
  if (present(config)) return SetupOutcome.present;
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(mergeJson(config, addition))}\n',
    );
  return SetupOutcome.written;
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

const _codexTable = '[mcp_servers.ritual]';

/// Codex's config is TOML: the `ritual` table is appended unless the file has one.
SetupOutcome _addCodexServer(File file) {
  final content = file.existsSync() ? file.readAsStringSync() : '';
  if (content.contains(_codexTable)) return SetupOutcome.present;
  final separator = content.isEmpty || content.endsWith('\n') ? '' : '\n';
  file
    ..createSync(recursive: true)
    ..writeAsStringSync(
      '$content$separator${content.isEmpty ? '' : '\n'}'
      '$_codexTable\ncommand = "ritual"\nargs = ["mcp"]\n',
    );
  return SetupOutcome.written;
}

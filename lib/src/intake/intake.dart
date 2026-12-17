import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/runner/runner.dart';

const intakeSkillName = 'ritual-intake';

/// The shipped `ritual-intake` skill (ARCHITECTURE §4.2), front matter included.
Future<String> intakeSkill() async {
  final uri = await Isolate.resolvePackageUri(
    Uri.parse('package:ritual_cli/agent_skills/$intakeSkillName/SKILL.md'),
  );
  return File.fromUri(uri!).readAsStringSync();
}

/// Arguments for an interactive `claude` that runs intake for task [id]: the skill as system
/// prompt, Ritual's MCP tools pre-approved, the goal as the first message. Writing the contract
/// still asks the human, who is present.
List<String> intakeArguments({
  required String skill,
  required String id,
  required String goal,
  required List<McpServer> mcpServers,
}) => [
  '--append-system-prompt', skill, //
  '--mcp-config', mcpConfigJson(mcpServers), //
  '--allowedTools',
  [
    for (final server in mcpServers) 'mcp__${server.name}',
    'Read',
    'Glob',
    'Grep',
  ].join(','),
  'Write the Ritual task contract with id $id for this goal: $goal',
];

/// What [installIntake] did with one file.
enum InstallOutcome { written, present, unreadable }

/// Sets up the user's own Claude Code for intake: the skill in `.claude/skills/` and the `ritual`
/// MCP server in `.mcp.json`. Existing files are kept; `.mcp.json` only gains the missing entry.
({InstallOutcome skill, InstallOutcome mcp}) installIntake(
  Directory root,
  String skill,
) {
  final skillFile = File(
    pathlib.join(root.path, '.claude', 'skills', intakeSkillName, 'SKILL.md'),
  );
  final skillOutcome = skillFile.existsSync()
      ? InstallOutcome.present
      : InstallOutcome.written;
  if (skillOutcome == InstallOutcome.written) {
    skillFile
      ..createSync(recursive: true)
      ..writeAsStringSync(skill);
  }
  return (skill: skillOutcome, mcp: _addMcpServer(root));
}

InstallOutcome _addMcpServer(Directory root) {
  final file = File(pathlib.join(root.path, '.mcp.json'));
  final Object? config;
  try {
    config = file.existsSync()
        ? jsonDecode(file.readAsStringSync())
        : <String, Object?>{};
  } on FormatException {
    return InstallOutcome.unreadable;
  }
  if (config is! Map<String, Object?>) return InstallOutcome.unreadable;
  final servers = config['mcpServers'] ?? <String, Object?>{};
  if (servers is! Map<String, Object?>) return InstallOutcome.unreadable;
  if (servers.containsKey('ritual')) return InstallOutcome.present;
  config['mcpServers'] = {
    ...servers,
    'ritual': const McpServer('ritual', 'ritual', ['mcp']).toJson(),
  };
  file.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(config)}\n',
  );
  return InstallOutcome.written;
}

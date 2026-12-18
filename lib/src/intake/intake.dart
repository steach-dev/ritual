import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/runner/runner.dart';

const intakeSkillName = 'ritual-intake';

/// The shipped `ritual-intake` skill (ARCHITECTURE §4.2), front matter included.
Future<String> intakeSkill() async {
  final uri = await Isolate.resolvePackageUri(
    Uri.parse('package:ritual_cli/agent_skills/$intakeSkillName/SKILL.md'),
  );
  return File.fromUri(uri!).readAsStringSync();
}

/// Arguments for an interactive session of [agent] that runs intake for task [id]: the skill
/// as instructions, Ritual's MCP tools, the goal as the first message. Writing the contract
/// still asks the human, who is present. Antigravity takes MCP servers only from its config
/// files, which `ritual init --agent antigravity` writes.
List<String> intakeArguments(
  RunnerKind agent, {
  required String skill,
  required String id,
  required String goal,
  required List<McpServer> mcpServers,
}) {
  final message =
      'Write the Ritual task contract with id $id for this goal: $goal';
  return switch (agent) {
    RunnerKind.claudeCode => [
      '--append-system-prompt', skill, //
      '--mcp-config', mcpConfigJson(mcpServers), //
      '--allowedTools',
      [
        for (final server in mcpServers) 'mcp__${server.name}',
        'Read',
        'Glob',
        'Grep',
      ].join(','),
      message,
    ],
    RunnerKind.codex => [
      '-c', 'developer_instructions=${jsonEncode(skill)}', //
      for (final server in mcpServers) ...[
        '-c',
        'mcp_servers.${server.name}.command=${jsonEncode(server.command)}',
        '-c',
        'mcp_servers.${server.name}.args=${jsonEncode(server.arguments)}',
      ],
      message,
    ],
    RunnerKind.antigravity => ['-i', '$skill\n\n$message'],
  };
}

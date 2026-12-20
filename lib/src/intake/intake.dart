import 'dart:convert';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/intake/bundled_agent_skills.dart';
import 'package:ritual_cli/src/runner/runner.dart';

const intakeSkillName = 'ritual-intake';
const verifySkillName = 'ritual-verify';

/// The packaged agent skills shipped with Ritual.
typedef AgentSkills = ({String intake, String verify});

/// The shipped `ritual-intake` skill (ARCHITECTURE §4.2), front matter included.
Future<String> intakeSkill() async => bundledIntakeSkill;

/// The shipped `ritual-verify` skill, front matter included.
Future<String> verifySkill() async => bundledVerifySkill;

/// Both shipped agent skills (`ritual-intake` and `ritual-verify`).
Future<AgentSkills> packagedAgentSkills() async =>
    (intake: bundledIntakeSkill, verify: bundledVerifySkill);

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

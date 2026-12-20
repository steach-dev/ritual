import 'dart:convert';
import 'dart:io';

import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:ritual_cli/src/runner/plan.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// What code checks in a plan before anything is edited (ARCHITECTURE §4.3): every file within
/// the contract scope, every reused symbol real, every test-verified criterion with a planned
/// test named after it.
List<String> checkPlan(Plan plan, Contract contract, ProjectIndex index) {
  final allowed = [for (final glob in contract.scope.allow) Glob(glob)];
  final symbols = {for (final symbol in index.symbols) symbol.name};
  return [
    for (final file in [...plan.filesToChange, ...plan.filesToCreate])
      if (!allowed.any((glob) => glob.matches(file)))
        '$file: outside the task scope (${contract.scope.allow.join(', ')})',
    for (final reuse in plan.reuse)
      if (!symbols.contains(_owner(reuse.symbol)))
        'reuse ${reuse.symbol}: no such symbol in the project',
    for (final criterion in contract.acceptance)
      if (criterion.verify.byTest &&
          !plan.tests.any(
            (test) =>
                test.criterion == criterion.id &&
                test.name.startsWith('${criterion.id}:'),
          ))
        "${criterion.id}: no planned test named '${criterion.id}: …'",
  ];
}

/// The top-level symbol a reuse entry names: `Ledger.query` and `Entry (its tags)` both name
/// their first identifier. shortcut: members are not indexed, so only the owner is checked;
/// check members too once the index records them.
String? _owner(String reference) =>
    RegExp(r'^\s*([A-Za-z_$][\w$]*)').firstMatch(reference)?.group(1);

const implementerRole = '''
You are the implementer in Ritual. Carry out the plan exactly, inside the contract scope.
- Edit and create only the files the plan lists. Never edit generated files or add dependencies
  unless the contract allows it. Do not run git.
- Write the planned tests, each named with its criterion id ("A1: ...").
- Check your work with the ritual_verify tool or dart analyze and dart test as you go.
- Stop when the plan is done; Ritual's gates decide whether it passes.''';

const repairerRole = '''
You are the repairer in Ritual. The gates below failed on the current change. Fix exactly those
failures, inside the contract scope, without widening the change or touching unrelated code.
Never edit generated files and do not run git.''';

String _contractBlock(Contract contract) =>
    '# Contract\n\n```yaml\n${contractToYaml(contract)}```';

String _planBlock(Object? plan) =>
    '# Plan\n\n```json\n${const JsonEncoder.withIndent('  ').convert(plan)}\n```';

/// The skills for a stage, as prompt text.
String skillsBlock(List<Skill> skills) => skills.isEmpty
    ? ''
    : [
        '# Skills',
        for (final skill in skills) '## ${skill.name}\n\n${skill.body}',
      ].join('\n\n');

/// The plan stage's context: the pack, the skills, and why the last plan was rejected.
String planContext(String pack, List<Skill> skills, List<String> errors) => [
  pack,
  skillsBlock(skills),
  if (errors.isNotEmpty)
    '# Your previous plan was rejected\n\n${errors.map((error) => '- $error').join('\n')}',
].where((part) => part.isNotEmpty).join('\n\n');

String implementPrompt(
  Contract contract,
  Object? plan,
  String pack,
  List<Skill> skills,
) => [
  _contractBlock(contract),
  _planBlock(plan),
  pack,
  skillsBlock(skills),
].where((part) => part.isNotEmpty).join('\n\n');

String repairPrompt(
  Contract contract,
  Object? plan,
  ({String diff, String digest}) failure,
  List<Skill> skills,
) => [
  _contractBlock(contract),
  _planBlock(plan),
  '# Failing gates\n\n${failure.digest}',
  '# Current change\n\n```diff\n${failure.diff}\n```',
  skillsBlock(skills),
].where((part) => part.isNotEmpty).join('\n\n');

/// The review stage's input: what was asked, what was planned, the change, and the gate evidence.
String reviewPrompt(
  Contract contract,
  Object? plan,
  ({String diff, String gates}) change,
  List<Skill> skills,
) => [
  _contractBlock(contract),
  _planBlock(plan),
  '# Gate results\n\n${change.gates}',
  '# Change\n\n```diff\n${change.diff}\n```',
  skillsBlock(skills),
].where((part) => part.isNotEmpty).join('\n\n');

/// The MCP servers every stage gets: Ritual's own tools on [project] and `dart mcp-server`.
/// Works both under `dart run` / snapshots and as a compiled AOT native executable.
List<McpServer> stageMcpServers(Directory project, Toolchain toolchain) => [
  McpServer('ritual', Platform.resolvedExecutable, [
    if (_isDartVm(Platform.resolvedExecutable)) Platform.script.toFilePath(),
    'mcp', '--project', project.absolute.path, //
  ]),
  McpServer('dart', toolchain.dart.first, [
    ...toolchain.dart.skip(1),
    'mcp-server',
  ]),
];

bool _isDartVm(String executable) {
  final name = pathlib.basename(executable).toLowerCase();
  return name == 'dart' || name == 'dart.exe';
}

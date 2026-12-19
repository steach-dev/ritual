import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/runner/plan.dart';
import 'package:ritual_cli/src/runner/review.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// The folder of one run's bundle: `.ritual/runs/<task>/<run>/`.
Directory bundleDir(Directory root, RunState state) => Directory(
  pathlib.join(root.path, '.ritual', 'runs', state.task, '${state.run}'),
);

/// The number for a new run of [task]: one past the highest bundle folder.
int nextRun(Directory root, String task) {
  final runs = Directory(pathlib.join(root.path, '.ritual', 'runs', task));
  if (!runs.existsSync()) return 1;
  final numbers = [
    for (final entry in runs.listSync().whereType<Directory>())
      ?int.tryParse(pathlib.basename(entry.path)),
  ];
  return numbers.fold(0, max) + 1;
}

/// What the change looks like, for the bundle: the diff stat and the full patch.
typedef BundleChange = ({String stat, String patch});

/// Writes `bundle.md` and its artifacts (diff, plan, findings, stage results) for [state];
/// returns the bundle file.
File writeBundle(
  Directory root,
  RunState state,
  Contract contract,
  BundleChange change, {
  File? screenshot,
}) {
  final folder = bundleDir(root, state)..createSync(recursive: true);
  void write(String name, String content) =>
      File(pathlib.join(folder.path, name)).writeAsStringSync(content);
  const json = JsonEncoder.withIndent('  ');
  write('diff.patch', change.patch);
  write('stages.json', '${json.convert(state.stages)}\n');
  if (state.plan != null) write('plan.json', '${json.convert(state.plan)}\n');
  if (state.findings case final findings?) {
    write('findings.json', '${json.convert(findings)}\n');
  }
  final bundle = File(pathlib.join(folder.path, 'bundle.md'))
    ..writeAsStringSync(bundleMarkdown(state, contract, change.stat));
  if (screenshot != null && screenshot.existsSync()) {
    screenshot.copySync(pathlib.join(folder.path, 'live.png'));
    bundle.writeAsStringSync(
      '\n## Screenshot\n\n![Running app](live.png)\n',
      mode: FileMode.append,
    );
  }
  return bundle;
}

/// `bundle.md` (ARCHITECTURE §3.9): the human's whole review surface for one run.
String bundleMarkdown(RunState state, Contract contract, String diffStat) =>
    '${['# ${state.task}: ${state.status.name.toUpperCase()}', if (state.reason.isNotEmpty) '```text\n${state.reason}\n```', '**Goal:** ${contract.goal}  \n'
        '**Branch:** `${state.branch}` from `${_short(state.base)}` · run ${state.run}', _criteria(state, contract), '## Change\n\n```text\n${diffStat.trimRight().isEmpty ? 'no changes' : diffStat.trimRight()}\n```', if (state.gates.isNotEmpty) _gates(state.gates), ?_warnings(state), ?_findings(state.findings), ?_decisions(state.plan), ?_repairs(state), _cost(state)].join('\n\n').replaceAll(RegExp(r'\n{3,}'), '\n\n')}\n';

String _short(String commit) =>
    commit.length > 7 ? commit.substring(0, 7) : commit;

String _criteria(RunState state, Contract contract) => [
  '## Criteria',
  '| Criterion | Verified by | Evidence | Result |',
  '|---|---|---|---|',
  for (final criterion in contract.acceptance)
    '| ${criterion.id}: ${_cell(criterion.text)} | ${criterion.verify.id} | '
        '${_evidence(state, criterion)} |',
].join('\n');

/// Evidence and result cells for [criterion].
String _evidence(RunState state, Criterion criterion) {
  if (state.gates.isEmpty) return '— | not reached';
  if (criterion.verify.byTest) {
    final tests = criterionTests(criterion, state.tests).toList();
    if (tests.isEmpty) return 'no test | **missing**';
    final names = [
      for (final test in tests) '`${_cell(test.name)}` (${test.file})',
    ].join('<br>');
    return '$names | ${tests.every((test) => test.passed) ? 'pass' : '**fail**'}';
  }
  if (criterion.verify == CriterionCheck.review) {
    final blocking = [
      for (final finding in state.findings ?? const <Finding>[])
        if (finding.criterion == criterion.id &&
            finding.severity == FindingSeverity.blocking)
          finding,
    ];
    if (state.findings == null) return 'reviewer | not reviewed';
    return 'reviewer | ${blocking.isEmpty ? 'no blocking finding' : '**${blocking.length} blocking**'}';
  }
  final probes = state.gates.where((gate) => gate.gate == GateId.probes);
  return probes.isEmpty
      ? 'G9 not run | **missing**'
      : 'G9 probes | ${probes.first.verdict.name}';
}

String _cell(String text) => text.replaceAll('|', r'\|').replaceAll('\n', ' ');

String _gates(List<GateRecord> gates) => [
  '## Gates',
  '| Gate | Result | Time |',
  '|---|---|---|',
  for (final record in gates)
    '| ${record.gate.number} ${record.gate.name} | ${record.verdict.name} | '
        '${(record.duration.inMilliseconds / 1000).toStringAsFixed(1)} s |',
].join('\n');

String? _warnings(RunState state) {
  final warnings = [
    for (final record in state.gates)
      if (record.verdict == Verdict.warn)
        '### ${record.gate.number} ${record.gate.name}\n\n```text\n${record.detail.trimRight()}\n```',
  ];
  return warnings.isEmpty ? null : '## Warnings\n\n${warnings.join('\n\n')}';
}

String? _findings(List<Finding>? findings) {
  if (findings == null) return null;
  if (findings.isEmpty) return '## Review\n\nNo findings.';
  return [
    '## Review',
    for (final finding in findings) '- **${finding.severity.name}** $finding',
  ].join('\n');
}

String? _decisions(Object? planJson) {
  final plan = parsePlan(planJson).plan;
  if (plan == null) return null;
  return [
    '## Decisions',
    '### Plan',
    [
      for (final (index, step) in plan.steps.indexed) '${index + 1}. $step',
    ].join('\n'),
    if (plan.reuse.isNotEmpty)
      '### Reused\n\n${[for (final reuse in plan.reuse) '- `${reuse.symbol}` (${reuse.file})'].join('\n')}',
    if (plan.risks.isNotEmpty)
      '### Risks\n\n${[for (final risk in plan.risks) '- $risk'].join('\n')}',
  ].join('\n\n');
}

/// Each gate round's failure count and what the repair after it said it did; for a blocked
/// run, the last fingerprint and digest too.
String? _repairs(RunState state) {
  if (state.fingerprints.isEmpty) return null;
  final repairs = [
    for (final stage in state.stages)
      if (stage.stage == Stage.repair) stage,
  ];
  return [
    '## Repair rounds',
    '| Round | Failures | Repair summary |',
    '|---|---|---|',
    for (final (index, round) in state.fingerprints.indexed)
      '| ${index + 1} | ${round.length} | '
          '${index < repairs.length ? _cell(_firstLine(repairs[index].text)) : '—'} |',
    if (state.status == RunStatus.blocked) ...[
      '',
      '### Last failure',
      '```text\n${state.fingerprints.last.join('\n')}\n```',
      '```text\n${state.digest.trimRight()}\n```',
    ],
  ].join('\n');
}

String _firstLine(String text) {
  final line = text.trim().split('\n').first;
  return line.length > 160 ? '${line.substring(0, 160)}…' : line;
}

String _cost(RunState state) {
  final minutes = state.elapsed.inMinutes;
  final seconds = state.elapsed.inSeconds % 60;
  return [
    '## Cost',
    '| Stage | Outcome | Tokens in / out | Turns | USD |',
    '|---|---|---|---|---|',
    for (final stage in state.stages)
      '| ${stage.stage.name} | ${stage.outcome.id} | '
          '${stage.usage.inputTokens} / ${stage.usage.outputTokens} | ${stage.usage.turns} | '
          '${stage.usage.costUsd.toStringAsFixed(2)} |',
    '',
    'Total \$${state.spentUsd.toStringAsFixed(2)} · wall clock '
        '${minutes}m ${seconds.toString().padLeft(2, '0')}s',
  ].join('\n');
}

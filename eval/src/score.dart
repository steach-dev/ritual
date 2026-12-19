import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:ritual_cli/src/verify/verify.dart';

import 'arms.dart';
import 'eval_task.dart';

/// One scored run (PLAN §4.2 metrics per task): a line of `results.jsonl`.
class EvalRecord {
  const EvalRecord({
    required this.task,
    required this.category,
    required this.arm,
    required this.seed,
    required this.status,
    required this.hiddenPass,
    required this.costUsd,
    required this.tokens,
    required this.seconds,
    required this.repairRounds,
    required this.filesTouched,
    required this.referenceFiles,
    required this.duplicates,
    required this.deprecations,
    required this.layerViolations,
  });

  factory EvalRecord.fromJson(Map<String, Object?> json) => EvalRecord(
    task: json['task']! as String,
    category: TaskCategory.values.firstWhere(
      (category) => category.id == json['category'],
    ),
    arm: Arm.values.firstWhere((arm) => arm.id == json['arm']),
    seed: json['seed']! as int,
    status: ArmStatus.values.byName(json['status']! as String),
    hiddenPass: json['hidden_pass']! as bool,
    costUsd: (json['cost_usd']! as num).toDouble(),
    tokens: json['tokens']! as int,
    seconds: json['seconds']! as int,
    repairRounds: json['repair_rounds']! as int,
    filesTouched: json['files_touched']! as int,
    referenceFiles: json['reference_files']! as int,
    duplicates: json['duplicates']! as int,
    deprecations: json['deprecations']! as int,
    layerViolations: json['layer_violations']! as int,
  );

  final String task;
  final TaskCategory category;
  final Arm arm;
  final int seed;
  final ArmStatus status;

  /// The hidden acceptance tests passed on the arm's final tree.
  final bool hiddenPass;
  final double costUsd;

  /// Input plus output tokens over every stage.
  final int tokens;
  final int seconds;
  final int repairRounds;
  final int filesTouched;
  final int referenceFiles;

  /// New declarations the reuse gate flags as near-duplicates of existing ones.
  final int duplicates;

  /// New deprecated-API uses on changed lines.
  final int deprecations;
  final int layerViolations;

  /// The run claimed green but the hidden tests fail: the trust metric.
  bool get falseGreen => status == ArmStatus.green && !hiddenPass;

  Map<String, Object?> toJson() => {
    'task': task,
    'category': category.id,
    'arm': arm.id,
    'seed': seed,
    'status': status.name,
    'hidden_pass': hiddenPass,
    'cost_usd': costUsd,
    'tokens': tokens,
    'seconds': seconds,
    'repair_rounds': repairRounds,
    'files_touched': filesTouched,
    'reference_files': referenceFiles,
    'duplicates': duplicates,
    'deprecations': deprecations,
    'layer_violations': layerViolations,
  };
}

/// The judged facts of [result]'s tree: the same judge for every arm.
Future<EvalRecord> score(
  EvalTask task,
  Arm arm,
  int seed,
  ArmResult result,
  Duration wallTime,
) async {
  final touched = await changedFiles(result.tree, result.base);
  final counts = await _judge(result.tree, result.base, task);
  return EvalRecord(
    task: task.id,
    category: task.category,
    arm: arm,
    seed: seed,
    status: result.status,
    hiddenPass: await hiddenTestsPass(task, result.tree),
    costUsd: result.usage.costUsd,
    tokens: result.usage.inputTokens + result.usage.outputTokens,
    seconds: wallTime.inSeconds,
    repairRounds: result.repairRounds,
    filesTouched: touched.length,
    referenceFiles: task.referenceFiles.length,
    duplicates: counts.duplicates,
    deprecations: counts.deprecations,
    layerViolations: counts.layers,
  );
}

/// Project files changed against [base], new ones included; Ritual's own state left out.
Future<List<String>> changedFiles(Directory tree, String base) async {
  await Process.run('git', [
    'add',
    '-A',
    '--intent-to-add',
    '.',
  ], workingDirectory: tree.path);
  final diff = await Process.run('git', [
    'diff', '--name-only', base, '--', '.', //
  ], workingDirectory: tree.path);
  return [
    for (final line in diff.stdout.toString().split('\n'))
      if (line.isNotEmpty && !line.startsWith('.ritual/')) line,
  ];
}

/// Reuse, analyzer and layer gates on [tree] against [base], counted.
Future<({int duplicates, int deprecations, int layers})> _judge(
  Directory tree,
  String base,
  EvalTask task,
) async {
  final contract =
      (parseContract(task.contractFile.readAsStringSync()) as ContractParsed)
          .contract;
  final results = await runGatesOn(
    openProject(tree),
    base: base,
    options: GateRunOptions(
      contract: Contract(
        id: contract.id,
        kind: contract.kind,
        goal: contract.goal,
        acceptance: contract.acceptance,
        scope: contract.scope,
        gates: const [GateId.analyze, GateId.layers, GateId.reuse],
      ),
    ),
  );
  int count(GateId gate, bool Function(FailureKey failure) keep) => [
    for (final result in results)
      if (result.gate == gate) ...result.failures.where(keep),
  ].length;
  return (
    duplicates: count(GateId.reuse, (_) => true),
    deprecations: count(
      GateId.analyze,
      (failure) => isDeprecationCode(failure.code),
    ),
    layers: count(GateId.layers, (_) => true),
  );
}

/// Copies [task]'s hidden tests into [tree] and runs only them; true when all pass.
Future<bool> hiddenTestsPass(EvalTask task, Directory tree) async {
  for (final path in task.hiddenFiles) {
    final target = File(pathlib.join(tree.path, path));
    target.parent.createSync(recursive: true);
    task.hidden(path).copySync(target.path);
  }
  final command = TestRunner.of(detect(tree)).command(Toolchain.resolve(tree));
  final result = await Process.run(command.first, [
    ...command.skip(1),
    ...task.hiddenFiles,
  ], workingDirectory: tree.path);
  return result.exitCode == 0;
}

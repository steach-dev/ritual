import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual/src/runner/review.dart';

/// Where a run is (ARCHITECTURE §4.3); a resumed run continues from here.
enum RunStep { plan, implement, gates, review, repair, finish, done }

enum RunStatus { running, green, blocked, aborted }

/// A run's progress, saved after every step to `.ritual/runs/<task>/state.json` so
/// `ritual run --resume` continues from the last completed step.
class RunState {
  RunState({
    required this.task,
    required this.base,
    this.step = RunStep.plan,
    this.status = RunStatus.running,
    this.reason = '',
    this.plan,
    this.planErrors = const [],
    this.planAttempts = 0,
    this.repairRounds = 0,
    this.fingerprints = const [],
    this.digest = '',
    this.spentUsd = 0,
    this.stageFailures = 0,
    this.stages = const [],
    this.findings,
  });

  factory RunState.fromJson(Map<String, Object?> json) => RunState(
    task: json['task']! as String,
    base: json['base']! as String,
    step: RunStep.values.byName(json['step']! as String),
    status: RunStatus.values.byName(json['status']! as String),
    reason: json['reason']! as String,
    plan: json['plan'],
    planErrors: [...(json['plan_errors']! as List).cast<String>()],
    planAttempts: json['plan_attempts']! as int,
    repairRounds: json['repair_rounds']! as int,
    fingerprints: [
      for (final round in json['fingerprints']! as List)
        [...(round as List).cast<String>()],
    ],
    digest: json['digest']! as String,
    spentUsd: (json['spent_usd']! as num).toDouble(),
    stageFailures: json['stage_failures']! as int,
    stages: [
      for (final stage in json['stages']! as List)
        stage as Map<String, Object?>,
    ],
    findings: json['findings'] == null
        ? null
        : parseFindings({'findings': json['findings']}).findings,
  );

  final String task;

  /// The commit the run started from; the change is measured against it.
  final String base;
  RunStep step;
  RunStatus status;

  /// Why the run stopped (blocked or aborted).
  String reason;

  /// The validated plan (plan.json shape), once planning succeeded.
  Object? plan;

  /// What was wrong with the last plan; the re-plan prompt carries it.
  List<String> planErrors;
  int planAttempts;
  int repairRounds;

  /// The failure fingerprint of each gate round, oldest first.
  List<List<String>> fingerprints;

  /// The failing gates' details, or the blocking findings, for the next repair; the gate report
  /// for the review once the gates are green.
  String digest;
  double spentUsd;

  /// Consecutive stage crashes; a second one blocks the run.
  int stageFailures;

  /// Each stage's result (`StageResult.toJson`) in order, for the bundle.
  List<Map<String, Object?>> stages;

  /// The reviewer's findings; null until the change was reviewed (it is reviewed once).
  List<Finding>? findings;

  String get branch => 'ritual/$task';

  Map<String, Object?> toJson() => {
    'task': task,
    'base': base,
    'branch': branch,
    'step': step.name,
    'status': status.name,
    'reason': reason,
    'plan': plan,
    'plan_errors': planErrors,
    'plan_attempts': planAttempts,
    'repair_rounds': repairRounds,
    'fingerprints': fingerprints,
    'digest': digest,
    'spent_usd': spentUsd,
    'stage_failures': stageFailures,
    'stages': stages,
    'findings': findings == null
        ? null
        : [for (final finding in findings!) finding.toJson()],
  };

  /// `.ritual/runs/<task>/state.json` under [root].
  static File file(Directory root, String task) =>
      File(pathlib.join(root.path, '.ritual', 'runs', task, 'state.json'));

  void save(Directory root) {
    file(root, task)
      ..parent.createSync(recursive: true)
      ..writeAsStringSync(
        '${const JsonEncoder.withIndent('  ').convert(toJson())}\n',
      );
  }

  /// The saved state of [task], or null when it never ran.
  static RunState? load(Directory root, String task) {
    final source = file(root, task);
    if (!source.existsSync()) return null;
    return RunState.fromJson(
      jsonDecode(source.readAsStringSync()) as Map<String, Object?>,
    );
  }
}

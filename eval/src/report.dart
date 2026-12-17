import 'arms.dart';
import 'eval_task.dart';
import 'score.dart';

/// Aggregates of one arm's records (PLAN §4.2 metrics, PRD §7 targets).
class ArmStats {
  ArmStats(this.arm, List<EvalRecord> records) : _records = records;

  final Arm arm;
  final List<EvalRecord> _records;

  int get runs => _records.length;
  int get passes => _records.where((record) => record.hiddenPass).length;
  double get passRate => runs == 0 ? 0 : passes / runs;

  /// Tasks whose every seed passed, over tasks run (pass^k).
  double get passAll {
    final byTask = <String, List<EvalRecord>>{};
    for (final record in _records) {
      (byTask[record.task] ??= []).add(record);
    }
    if (byTask.isEmpty) return 0;
    return byTask.values
            .where((runs) => runs.every((record) => record.hiddenPass))
            .length /
        byTask.length;
  }

  /// Arms that report green (Ritual ones); the baseline only claims done.
  bool get reportsGreen => _records.any(
    (record) =>
        record.status != ArmStatus.done && record.status != ArmStatus.failed,
  );
  int get greens =>
      _records.where((record) => record.status == ArmStatus.green).length;
  double? get falseGreenRate => !reportsGreen || greens == 0
      ? null
      : _records.where((record) => record.falseGreen).length / greens;
  double? get zeroTouch => reportsGreen ? greens / runs : null;

  double? get tokensPerSuccess => passes == 0
      ? null
      : _records.fold(0, (sum, record) => sum + record.tokens) / passes;
  double get costUsd => _records.fold(0, (sum, record) => sum + record.costUsd);
  double? get medianFilesRatio => _median([
    for (final record in _records)
      if (record.referenceFiles > 0)
        record.filesTouched / record.referenceFiles,
  ]);
  double? get medianSeconds =>
      _median([for (final record in _records) record.seconds.toDouble()]);
  double get meanRepairs => runs == 0
      ? 0
      : _records.fold(0, (sum, record) => sum + record.repairRounds) / runs;
  int get duplicates =>
      _records.fold(0, (sum, record) => sum + record.duplicates);
  int get deprecations =>
      _records.fold(0, (sum, record) => sum + record.deprecations);
  int get layerViolations =>
      _records.fold(0, (sum, record) => sum + record.layerViolations);

  double passRateOf(TaskCategory category) {
    final runs = _records.where((record) => record.category == category);
    return runs.isEmpty
        ? double.nan
        : runs.where((record) => record.hiddenPass).length / runs.length;
  }
}

double? _median(List<double> values) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

String _percent(double? value) => value == null || value.isNaN
    ? 'n/a'
    : '${(value * 100).toStringAsFixed(0)}%';

String _number(double? value, [int digits = 1]) =>
    value == null ? 'n/a' : value.toStringAsFixed(digits);

/// `report.md` for [records]: PRD §7 targets (B vs A), per-arm metrics, per-category pass rates,
/// and the ablation table that feeds the keep/cut decisions.
String reportMarkdown(List<EvalRecord> records) {
  final stats = {
    for (final arm in Arm.values)
      if (records.any((record) => record.arm == arm))
        arm: ArmStats(arm, [
          for (final record in records)
            if (record.arm == arm) record,
        ]),
  };
  final seeds = {for (final record in records) record.seed}.length;
  final tasks = {for (final record in records) record.task}.length;
  return [
    '# Ritual eval report',
    '$tasks tasks · $seeds seed(s) · ${records.length} runs · '
        '\$${records.fold<double>(0, (sum, record) => sum + record.costUsd).toStringAsFixed(2)} spent',
    ?_targets(stats[Arm.baseline], stats[Arm.ritual]),
    _arms(stats.values.toList()),
    _categories(stats.values.toList()),
    ?_ablations(stats),
  ].join('\n\n');
}

String? _targets(ArmStats? baseline, ArmStats? ritual) {
  if (baseline == null || ritual == null) return null;
  String row(String metric, String target, String value, bool? met) =>
      '| $metric | $target | $value | ${met == null
          ? 'n/a'
          : met
          ? 'met'
          : '**not met**'} |';
  final delta = (ritual.passRate - baseline.passRate) * 100;
  final tokens = ritual.tokensPerSuccess;
  final baseTokens = baseline.tokensPerSuccess;
  final falseGreen = ritual.falseGreenRate;
  final zeroTouch = ritual.zeroTouch;
  final files = ritual.medianFilesRatio;
  return [
    '## PRD targets (B against A)',
    '| Metric | Target | B | Result |',
    '|---|---|---|---|',
    row(
      'Hidden-acceptance pass rate',
      '≥ A + 20 points',
      '${_percent(ritual.passRate)} vs ${_percent(baseline.passRate)} '
          '(${delta >= 0 ? '+' : ''}${delta.toStringAsFixed(0)})',
      delta >= 20,
    ),
    row(
      'False-green rate',
      '≤ 5%',
      _percent(falseGreen),
      falseGreen == null ? null : falseGreen <= 0.05,
    ),
    row(
      'Zero-touch completion',
      '≥ 60%',
      _percent(zeroTouch),
      zeroTouch == null ? null : zeroTouch >= 0.6,
    ),
    row(
      'Tokens per successful task',
      '≤ A (${_number(baseTokens, 0)})',
      _number(tokens, 0),
      tokens == null || baseTokens == null ? null : tokens <= baseTokens,
    ),
    row(
      'Median files touched / reference',
      '≤ 1.5×',
      _number(files, 2),
      files == null ? null : files <= 1.5,
    ),
  ].join('\n');
}

String _arms(List<ArmStats> arms) => [
  '## Arms',
  '| Arm | Runs | pass@1 | pass^k | False-green | Zero-touch | Tokens/success | USD | '
      'Median s | Repairs | Files ratio | Dupes | Deprecations | Layer violations |',
  '|---|---|---|---|---|---|---|---|---|---|---|---|---|---|',
  for (final stats in arms)
    '| ${stats.arm.id} ${stats.arm.description} | ${stats.runs} | ${_percent(stats.passRate)} | '
        '${_percent(stats.passAll)} | ${_percent(stats.falseGreenRate)} | ${_percent(stats.zeroTouch)} | '
        '${_number(stats.tokensPerSuccess, 0)} | ${stats.costUsd.toStringAsFixed(2)} | '
        '${_number(stats.medianSeconds, 0)} | ${stats.meanRepairs.toStringAsFixed(1)} | '
        '${_number(stats.medianFilesRatio, 2)} | ${stats.duplicates} | ${stats.deprecations} | '
        '${stats.layerViolations} |',
].join('\n');

String _categories(List<ArmStats> arms) => [
  '## pass@1 by category',
  '| Category | ${[for (final stats in arms) stats.arm.id].join(' | ')} |',
  '|---|${[for (final _ in arms) '---'].join('|')}|',
  for (final category in TaskCategory.values)
    '| ${category.id} | ${[for (final stats in arms) _percent(stats.passRateOf(category))].join(' | ')} |',
].join('\n');

/// One row per ablation run: what removing the component did to B. A component whose removal
/// moves nothing is a cut (or opt-in) candidate (PLAN §4.2 decision rule).
String? _ablations(Map<Arm, ArmStats> stats) {
  final ritual = stats[Arm.ritual];
  final rows = [
    for (final MapEntry(key: arm, value: ablated) in stats.entries)
      if (arm.removes case final component? when ritual != null)
        _ablationRow(component, arm, ritual, ablated),
  ];
  if (rows.isEmpty) return null;
  return [
    '## Ablations (each against B)',
    '| Removed | Arm | Δ pass@1 | Δ own metric | Suggestion |',
    '|---|---|---|---|---|',
    ...rows,
    '',
    'Suggestions are mechanical; record the decision in docs/PLAN.md with the run id.',
  ].join('\n');
}

String _ablationRow(
  String component,
  Arm arm,
  ArmStats ritual,
  ArmStats ablated,
) {
  final passDelta = (ablated.passRate - ritual.passRate) * 100;
  final (String metric, bool worse) = switch (arm) {
    Arm.noReview => (
      'false-green ${_percent(ablated.falseGreenRate)} vs ${_percent(ritual.falseGreenRate)}',
      (ablated.falseGreenRate ?? 0) > (ritual.falseGreenRate ?? 0),
    ),
    Arm.noReuse => (
      'duplicates ${ablated.duplicates} vs ${ritual.duplicates}',
      ablated.duplicates > ritual.duplicates,
    ),
    Arm.singleSession => (
      'tokens/success ${_number(ablated.tokensPerSuccess, 0)} vs ${_number(ritual.tokensPerSuccess, 0)}',
      false,
    ),
    _ => ('—', false),
  };
  final keep = passDelta < 0 || worse;
  return '| $component | ${arm.id} | ${passDelta >= 0 ? '+' : ''}${passDelta.toStringAsFixed(0)} | '
      '$metric | ${keep ? 'keep' : 'cut or opt-in candidate'} |';
}

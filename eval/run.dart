// Product eval (PLAN §4.2): runs tasks × arms × seeds with the real `claude` CLI and appends one
// scored line per run to <out>/results.jsonl. Costs real money: each run is capped by
// --budget-usd and the whole invocation by --max-total-usd. Rerunning skips finished runs.
// Run: dart run eval/run.dart --tasks a,b --arms A,B --seeds 1 --out eval/results/smoke
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/runner/claude_code_runner.dart';

import 'src/arms.dart';
import 'src/eval_task.dart';
import 'src/score.dart';
import 'src/workspace.dart';

Future<void> main(List<String> arguments) async {
  final options =
      (ArgParser()
            ..addOption(
              'tasks',
              help: 'Comma-separated task ids; all when omitted.',
            )
            ..addOption('arms', defaultsTo: 'A,B')
            ..addOption('seeds', defaultsTo: '1')
            ..addOption('budget-usd', defaultsTo: '3')
            ..addOption('max-total-usd', defaultsTo: '25')
            ..addOption('out', defaultsTo: 'eval/results/latest'))
          .parse(arguments);
  final wanted = options.option('tasks')?.split(',').toSet();
  final tasks = [
    for (final task in loadTasks(Directory('eval/tasks')))
      if (wanted == null || wanted.contains(task.id)) task,
  ];
  final arms = [
    for (final id in options.option('arms')!.split(','))
      Arm.values.firstWhere((arm) => arm.id == id),
  ];
  final session = _Session(
    out: Directory(options.option('out')!)..createSync(recursive: true),
    budget: double.parse(options.option('budget-usd')!),
    cap: double.parse(options.option('max-total-usd')!),
  );
  final seeds = int.parse(options.option('seeds')!);
  for (final task in tasks) {
    for (final arm in arms) {
      for (var seed = 1; seed <= seeds; seed++) {
        if (!await session.runOne(task, arm, seed)) return;
      }
    }
  }
}

/// One invocation: where results go, the per-run budget, the spending cap, what already ran.
class _Session {
  _Session({required this.out, required this.budget, required this.cap});

  final Directory out;
  final double budget;
  final double cap;
  final _scratch = Directory.systemTemp.createTempSync('ritual_eval_');
  late final _results = File(pathlib.join(out.path, 'results.jsonl'));
  late final _done = _finished(_results);
  late double _spent = _done.values.fold<double>(0, (sum, cost) => sum + cost);

  /// Runs and records [task] × [arm] × [seed] unless it already ran; false once the cap is hit
  /// or the agent stops answering.
  Future<bool> runOne(EvalTask task, Arm arm, int seed) async {
    if (_done.containsKey('${task.id}/${arm.id}/$seed')) return true;
    if (_spent + budget > cap) {
      stdout.writeln(
        'Stopping: \$${_spent.toStringAsFixed(2)} spent, cap \$$cap.',
      );
      return false;
    }
    final record = await _score(task, arm, seed);
    if (record == null) return true;
    if (record.tokens == 0) {
      // The agent never ran (usage limit, API outage): not a result, and every later run would
      // fail the same way.
      stdout.writeln(
        'Stopping: ${task.id} ${arm.id} seed $seed used no tokens; the agent is unavailable '
        '(usage limit?). Rerun the same command later to continue.',
      );
      return false;
    }
    _spent += record.costUsd;
    _results.writeAsStringSync(
      '${jsonEncode(record)}\n',
      mode: FileMode.append,
    );
    stdout.writeln(
      '${task.id} ${arm.id} seed $seed: ${record.status.name}, hidden '
      '${record.hiddenPass ? 'pass' : 'FAIL'}, \$${record.costUsd.toStringAsFixed(2)} '
      '(total \$${_spent.toStringAsFixed(2)})',
    );
    return true;
  }

  /// One run; harness failures go to errors.log and yield null rather than a fake score.
  Future<EvalRecord?> _score(EvalTask task, Arm arm, int seed) async {
    final clock = Stopwatch()..start();
    try {
      final workspace = await prepareWorkspace(
        task,
        repos: Directory('eval/repos'),
        scratch: _scratch,
        budgetUsd: budget,
      );
      final result = await runArm(
        arm,
        task,
        workspace,
        const ClaudeCodeRunner(),
      );
      return await score(task, arm, seed, result, clock.elapsed);
    } on Exception catch (error) {
      File(pathlib.join(out.path, 'errors.log')).writeAsStringSync(
        '${task.id} ${arm.id} seed $seed: $error\n',
        mode: FileMode.append,
      );
      stderr.writeln(
        '${task.id} ${arm.id} seed $seed: harness error, see errors.log',
      );
      return null;
    }
  }
}

/// Finished runs in [results] ("task/arm/seed" → cost), so a rerun continues where it stopped.
Map<String, double> _finished(File results) {
  if (!results.existsSync()) return {};
  final records = [
    for (final line in results.readAsLinesSync())
      if (line.isNotEmpty)
        EvalRecord.fromJson(jsonDecode(line) as Map<String, Object?>),
  ];
  return {
    for (final record in records)
      '${record.task}/${record.arm.id}/${record.seed}': record.costUsd,
  };
}

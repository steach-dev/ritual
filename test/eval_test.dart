import 'dart:io';

import 'package:test/test.dart';

import '../eval/src/arms.dart';
import '../eval/src/eval_task.dart';
import '../eval/src/report.dart';
import '../eval/src/score.dart';
import 'helpers/git_project.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

EvalRecord _record(
  String task,
  Arm arm,
  int seed, {
  required bool pass,
  ArmStatus status = ArmStatus.green,
  TaskCategory category = TaskCategory.feature,
  int tokens = 1000,
  int files = 2,
  int duplicates = 0,
}) => EvalRecord(
  task: task,
  category: category,
  arm: arm,
  seed: seed,
  status: status,
  hiddenPass: pass,
  costUsd: 0.5,
  tokens: tokens,
  seconds: 60,
  repairRounds: arm == Arm.baseline ? 0 : 1,
  filesTouched: files,
  referenceFiles: 2,
  duplicates: duplicates,
  deprecations: 0,
  layerViolations: 0,
);

/// Two tasks, two seeds: A passes 1 of 4, B 3 of 4 with one false green, C3 like B with more
/// duplicates.
final _records = [
  for (final seed in [1, 2]) ...[
    _record(
      't1',
      Arm.baseline,
      seed,
      pass: seed == 1,
      status: ArmStatus.done,
      tokens: 3000,
    ),
    _record(
      't2',
      Arm.baseline,
      seed,
      pass: false,
      status: ArmStatus.done,
      category: TaskCategory.fix,
      tokens: 3000,
      files: 6,
    ),
    _record('t1', Arm.ritual, seed, pass: true),
    _record(
      't2',
      Arm.ritual,
      seed,
      pass: seed == 1,
      category: TaskCategory.fix,
    ),
    _record('t1', Arm.noReuse, seed, pass: true, duplicates: 2),
    _record(
      't2',
      Arm.noReuse,
      seed,
      pass: seed == 1,
      category: TaskCategory.fix,
    ),
  ],
];

void main() {
  group('Given scored runs of arms A, B and C3', () {
    group('When the report is rendered', () {
      late String report;
      setUp(() => report = reportMarkdown(_records));

      test('Then it equals test/goldens/eval_report.md', () {
        expectGolden(report, 'test/goldens/eval_report.md');
      });
    });
  });

  group('Given a task folder whose task.yaml names an unknown category', () {
    final tasks = tempDirPerTest('ritual_eval_tasks_');
    setUp(() {
      writeFile(tasks(), 'odd/task.yaml', 'repo: dart_text\ncategory: chore\n');
      writeFile(tasks(), 'odd/contract.yaml', 'id: odd\n');
      writeFile(tasks(), 'odd/hidden/test/odd_test.dart', '');
    });

    group('When the tasks are loaded', () {
      late Object? error;
      setUp(() {
        try {
          loadTasks(tasks());
          error = null;
        } on FormatException catch (caught) {
          error = caught;
        }
      });

      test('Then loading fails naming the task', () {
        expect('$error', contains('odd/task.yaml'));
      });
    });
  });

  group('Given the committed eval tasks', () {
    group('When they are loaded', () {
      late List<EvalTask> tasks;
      setUp(() => tasks = loadTasks(Directory('eval/tasks')));

      test('Then every task has a repo folder and a reference solution', () {
        expect([
          for (final task in tasks)
            if (!Directory('eval/repos/${task.repo}').existsSync() ||
                task.referenceFiles.isEmpty)
              task.id,
        ], isEmpty);
      });
    });
  });
}

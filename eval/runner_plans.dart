// feat-014 acceptance: plan stages through the real `claude` CLI on fixture copies must return
// schema-valid plans (20/20) and change no files. Costs real money: each run is capped.
// Run: dart run eval/runner_plans.dart [runs=20] [budget_usd=0.30]
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/runner/claude_code_runner.dart';
import 'package:ritual_cli/src/runner/plan.dart';
import 'package:ritual_cli/src/runner/runner.dart';

typedef _Task = ({String fixture, Contract contract});

Contract _contract(
  String goal,
  List<String> allow,
  CriterionCheck check,
  String criterion,
) => Contract(
  id: 'eval',
  kind: TaskKind.feature,
  goal: goal,
  acceptance: [Criterion(id: 'A1', text: criterion, verify: check)],
  scope: (allow: allow, denyNewDependencies: true),
);

final _tasks = <_Task>[
  (
    fixture: 'flutter_riverpod_app',
    contract: _contract(
      'Users can change their avatar from the profile screen.',
      ['lib/features/profile/**', 'test/features/profile/**'],
      CriterionCheck.widgetTest,
      'Tapping the avatar opens a picker.',
    ),
  ),
  (
    fixture: 'flutter_bloc_app',
    contract: _contract(
      'Add a decrement button to the counter page.',
      ['lib/counter/**', 'test/**'],
      CriterionCheck.widgetTest,
      'Tapping decrement lowers the count by one.',
    ),
  ),
  (
    fixture: 'shelf_server',
    contract: _contract(
      'Add DELETE /todos/<id> that answers 204.',
      ['lib/**', 'test/**'],
      CriterionCheck.unitTest,
      'DELETE /todos/3 answers 204.',
    ),
  ),
  (
    fixture: 'dart_cli',
    contract: _contract(
      'Add a --lang es flag that greets in Spanish.',
      ['lib/**', 'bin/**', 'test/**'],
      CriterionCheck.unitTest,
      "greet --lang es Ada prints 'Hola, Ada!'.",
    ),
  ),
  (
    fixture: 'dart_pkg',
    contract: _contract(
      'slugify trims leading and trailing hyphens.',
      ['lib/**', 'test/**'],
      CriterionCheck.unitTest,
      "slugify('--a b--') returns 'a-b'.",
    ),
  ),
];

Future<void> main(List<String> arguments) async {
  final runs = arguments.isEmpty ? 20 : int.parse(arguments.first);
  final budget = arguments.length < 2 ? 0.30 : double.parse(arguments[1]);
  var valid = 0;
  var cost = 0.0;
  for (var run = 0; run < runs; run++) {
    final task = _tasks[run % _tasks.length];
    final (:ok, :line, :usd) = await _planOnce(task, budget);
    if (ok) valid++;
    cost += usd;
    stdout.writeln('${run + 1}/$runs ${task.fixture}: $line');
  }
  stdout.writeln(
    'schema-valid plans: $valid/$runs, total \$${cost.toStringAsFixed(3)}',
  );
  exitCode = valid == runs ? 0 : 1;
}

Future<({bool ok, String line, double usd})> _planOnce(
  _Task task,
  double budget,
) async {
  final copy = Directory.systemTemp.createTempSync('ritual_eval_');
  try {
    await _copy(Directory(pathlib.join('fixtures', task.fixture)), copy);
    await Process.run('dart', [
      'pub',
      'get',
      '--offline',
    ], workingDirectory: copy.path);
    final before = _snapshot(copy);
    final project = openProject(copy);
    final result = await const ClaudeCodeRunner().run(
      planRequest(
        contract: task.contract,
        pack: buildPack(project, task.contract.goal).toMarkdown(),
        workingDirectory: copy,
        budget: (usd: budget, time: null),
      ),
    );
    final errors = parsePlan(result.output).errors;
    final changed = _snapshot(copy) != before;
    final ok =
        result.outcome == StageOutcome.completed && errors.isEmpty && !changed;
    return (
      ok: ok,
      line:
          '${result.outcome.id}, ${errors.isEmpty ? 'valid' : errors.join('; ')}'
          '${changed ? ', FILES CHANGED' : ''}, \$${result.usage.costUsd}, '
          '${result.usage.turns} turns, denials ${result.permissionDenials}'
          '${result.error.isEmpty ? '' : ', ${result.error}'}',
      usd: result.usage.costUsd,
    );
  } finally {
    copy.deleteSync(recursive: true);
  }
}

Future<void> _copy(Directory from, Directory to) async =>
    Process.run('cp', ['-R', '${from.path}/.', to.path]);

/// Project files (outside tool caches and Ritual's own folder) with sizes and times.
String _snapshot(Directory root) {
  final entries = [
    for (final file in root.listSync(recursive: true).whereType<File>())
      if (!file.path.contains('/.dart_tool/') &&
          !file.path.contains('/.ritual/'))
        '${file.path}:${file.lengthSync()}:${file.lastModifiedSync()}',
  ]..sort();
  return entries.join('\n');
}

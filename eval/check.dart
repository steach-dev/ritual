// Free self-check of the eval tasks (no LLM): every contract is valid on its repo, the hidden
// tests fail on the untouched repo, and pass once the reference solution is applied. A task
// that fails this measures nothing. The reference must also keep the repo's own tests green. Run: dart run eval/check.dart [task-id ...]
import 'dart:io';

import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

import 'src/eval_task.dart';
import 'src/score.dart';
import 'src/workspace.dart';

Future<void> main(List<String> arguments) async {
  final tasks = [
    for (final task in loadTasks(Directory('eval/tasks')))
      if (arguments.isEmpty || arguments.contains(task.id)) task,
  ];
  final scratch = Directory.systemTemp.createTempSync('ritual_eval_check_');
  var broken = 0;
  for (final task in tasks) {
    final problems = await _check(task, scratch);
    broken += problems.isEmpty ? 0 : 1;
    stdout.writeln(
      problems.isEmpty
          ? 'ok    ${task.id}'
          : 'FAIL  ${task.id}\n${problems.map((problem) => '      $problem').join('\n')}',
    );
  }
  stdout.writeln('${tasks.length - broken}/${tasks.length} tasks sound');
  exitCode = broken == 0 ? 0 : 1;
}

Future<List<String>> _check(EvalTask task, Directory scratch) async {
  final Directory workspace;
  try {
    workspace = await prepareWorkspace(
      task,
      repos: Directory('eval/repos'),
      scratch: scratch,
      budgetUsd: 1,
    );
  } on Exception catch (error) {
    return ['workspace: $error'];
  }
  final contractErrors = checkContractText(
    task.contractFile.readAsStringSync(),
    openProject(workspace),
  ).errors;
  final baseCopy = await prepareWorkspace(
    task,
    repos: Directory('eval/repos'),
    scratch: scratch,
    budgetUsd: 1,
  );
  final failsOnBase = !await hiddenTestsPass(task, baseCopy);
  for (final path in task.referenceFiles) {
    final target = File('${workspace.path}/$path')
      ..parent.createSync(recursive: true);
    task.reference(path).copySync(target.path);
  }
  return [
    for (final error in contractErrors) 'contract: $error',
    if (task.referenceFiles.isEmpty) 'no reference solution',
    if (!failsOnBase) 'hidden tests already pass on the untouched repo',
    if (!await hiddenTestsPass(task, workspace))
      'hidden tests fail with the reference solution',
    if (!await _suitePasses(workspace))
      "the repo's own tests fail with the reference solution",
  ];
}

/// Whether the whole test suite of [tree] passes.
Future<bool> _suitePasses(Directory tree) async {
  final command = TestRunner.of(detect(tree)).command(Toolchain.resolve(tree));
  final result = await Process.run(
    command.first,
    command.skip(1).toList(),
    workingDirectory: tree.path,
  );
  return result.exitCode == 0;
}

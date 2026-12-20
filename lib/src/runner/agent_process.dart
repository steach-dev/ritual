import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// What an agent process printed, and how it ended.
typedef AgentOutput = ({String stdout, String stderr, int exitCode});

/// Runs one stage as [executable] with [arguments] in the request's working directory, writes
/// [input] to its stdin, and hands its output to [parse]. A process that cannot start is a
/// failed stage; one still running when [StageRequest.timeLimit] runs out is killed and counts
/// as over budget.
Future<StageResult> runAgentProcess(
  StageRequest request,
  String executable,
  List<String> arguments, {
  required StageResult Function(AgentOutput output) parse,
  String input = '',
}) async {
  final Process process;
  try {
    process = await Process.start(
      executable,
      arguments,
      workingDirectory: request.workingDirectory.path,
      runInShell: needsShell(executable),
    );
  } on ProcessException catch (error) {
    return StageResult(
      stage: request.stage,
      outcome: StageOutcome.failed,
      error: 'could not start $executable: ${error.message.trim()}',
    );
  }
  final stdoutText = process.stdout.transform(utf8.decoder).join();
  final stderrText = process.stderr.transform(utf8.decoder).join();
  try {
    process.stdin.write(input);
    await process.stdin.close();
  } on IOException {
    // It exited without reading its input; its exit code and stderr say why.
  }
  final outcome = await _waitForExit(process, request);
  if (outcome case final early?) return early;
  return parse((
    stdout: await stdoutText,
    stderr: await stderrText,
    exitCode: await process.exitCode,
  ));
}

Future<StageResult?> _waitForExit(Process process, StageRequest request) async {
  var aborted = false;
  if (request.abort case final cancel?) {
    unawaited(
      cancel.then((_) {
        aborted = true;
        process.kill();
      }),
    );
  }
  final limit = request.timeLimit;
  try {
    if (limit == null) {
      await process.exitCode;
    } else {
      await process.exitCode.timeout(limit);
    }
  } on TimeoutException {
    process.kill();
    return StageResult(
      stage: request.stage,
      outcome: StageOutcome.budgetExceeded,
      error: 'stopped after ${limit!.inMinutes} minutes (run time budget)',
    );
  }
  if (!aborted) return null;
  return StageResult(
    stage: request.stage,
    outcome: StageOutcome.failed,
    error: 'interrupted',
  );
}

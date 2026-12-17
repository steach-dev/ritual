import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/runner/runner.dart';

/// One scripted stage: the files it writes (null content deletes) and what it answers.
class FakeStep {
  const FakeStep({
    this.edits = const {},
    this.output,
    this.outcome = StageOutcome.completed,
    this.usage = const StageUsage(),
  });

  /// Project-relative path → new content; null deletes the file.
  final Map<String, String?> edits;
  final Object? output;
  final StageOutcome outcome;
  final StageUsage usage;
}

/// Plays [FakeStep]s in order, applying their edits in the request's working directory, so
/// orchestrator tests drive every transition without an LLM. Throws when the script runs out:
/// an unexpected extra stage is a test failure, not a silent pass.
class FakeRunner implements AgentRunner {
  FakeRunner(List<FakeStep> script) : _script = [...script];

  final List<FakeStep> _script;

  /// Every request received, in order.
  final requests = <StageRequest>[];

  @override
  Future<StageResult> run(StageRequest request) async {
    requests.add(request);
    if (_script.isEmpty) {
      throw StateError('FakeRunner has no step for ${request.stage.name}');
    }
    final step = _script.removeAt(0);
    for (final MapEntry(key: path, value: content) in step.edits.entries) {
      final file = File(pathlib.join(request.workingDirectory.path, path));
      if (content == null) {
        if (file.existsSync()) file.deleteSync();
      } else {
        file.parent.createSync(recursive: true);
        file.writeAsStringSync(content);
      }
    }
    return StageResult(
      stage: request.stage,
      outcome: step.outcome,
      output: step.output,
      usage: step.usage,
    );
  }
}

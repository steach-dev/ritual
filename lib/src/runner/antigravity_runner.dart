import 'dart:convert';

import 'package:ritual_cli/src/runner/agent_process.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// Runs a stage as `agy -p --output-format json` (Antigravity CLI). Read-only stages run in
/// plan mode; edit stages may accept edits and run `dart` and `flutter`. Antigravity takes MCP
/// servers only from its config files, so stages get the ones `ritual init --agent
/// antigravity` wrote to `.agents/mcp_config.json`. It reports tokens but not cost, so only
/// the run's time budget can stop a stage early.
class AntigravityRunner implements AgentRunner {
  const AntigravityRunner({this.executable = 'agy', this.model});

  final String executable;

  /// Null uses Antigravity's default model.
  final String? model;

  @override
  Future<StageResult> run(StageRequest request) => runAgentProcess(
    request,
    executable,
    antigravityArguments(request, model: model),
    parse: (output) => parseAntigravityResult(request.stage, output),
  );
}

/// The `agy` arguments for [request]. Print mode has no system-prompt flag, so the role leads
/// the prompt.
/// shortcut: the prompt is one argument, which Linux caps at 128 KiB; move it to
/// `--input-format stream-json` on stdin if context packs ever grow that large.
List<String> antigravityArguments(StageRequest request, {String? model}) {
  final schema = request.outputSchema;
  return [
    '-p', '${request.role}\n\n${request.prompt}', //
    '--output-format', 'json', //
    '--mode', request.stage.readOnly ? 'plan' : 'accept-edits', //
    '--settings', jsonEncode({'permissions': _permissions(request.stage)}), //
    if (schema != null) ...['--json-schema', jsonEncode(schema)],
    if (model != null) ...['--model', model],
  ];
}

/// Print mode quietly refuses any tool the rules do not allow.
Map<String, List<String>> _permissions(Stage stage) => {
  'allow': [
    if (!stage.readOnly) ...[
      'command(dart)',
      'command(flutter)',
      'command(fvm)',
      'command(dart_frog)',
      'command(serverpod)',
    ],
  ],
  'deny': [
    'command(git)',
    if (stage.readOnly) ...['write_file', 'edit_file'],
  ],
};

/// Reads the result object `agy -p --output-format json` prints as its last line.
StageResult parseAntigravityResult(Stage stage, AgentOutput output) {
  final result = const LineSplitter()
      .convert(output.stdout)
      .reversed
      .map(_decode)
      .whereType<Map<String, Object?>>()
      .firstOrNull;
  if (result == null) {
    return StageResult(
      stage: stage,
      outcome: StageOutcome.failed,
      error:
          'no result from the agent (exit ${output.exitCode}): '
          '${output.stderr.trim()}',
    );
  }
  final text = switch (result['response']) {
    final String text => text,
    _ => '',
  };
  final usage = _usage(result);
  if (result['status'] != 'SUCCESS') {
    return StageResult(
      stage: stage,
      outcome: StageOutcome.failed,
      text: text,
      usage: usage,
      error: switch (result['error']) {
        final String error when error.isNotEmpty => error,
        _ => 'the agent ended with status ${result['status']}',
      },
    );
  }
  return StageResult(
    stage: stage,
    outcome: StageOutcome.completed,
    output: result['structured_output'],
    text: text,
    usage: usage,
  );
}

Object? _decode(String line) {
  try {
    return jsonDecode(line);
  } on FormatException {
    return null;
  }
}

StageUsage _usage(Map<String, Object?> result) {
  final used = switch (result['usage']) {
    final Map<String, Object?> used => used,
    _ => const <String, Object?>{},
  };
  int count(Object? tokens) => tokens is int ? tokens : 0;
  return StageUsage(
    inputTokens: count(used['input_tokens']),
    outputTokens: count(used['output_tokens']) + count(used['thinking_tokens']),
    cacheReadTokens: count(used['cache_read_tokens']),
    turns: count(result['num_turns']),
  );
}

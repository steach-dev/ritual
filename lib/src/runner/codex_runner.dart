import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/runner/agent_process.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// Runs a stage as `codex exec --json`. The prompt goes in on stdin; the role becomes Codex's
/// developer instructions; read-only stages run in Codex's read-only sandbox. Codex reports
/// tokens but not cost, so only the run's time budget can stop a stage early.
class CodexRunner implements AgentRunner {
  const CodexRunner({this.executable = 'codex', this.model});

  final String executable;

  /// Null uses Codex's default model.
  final String? model;

  @override
  Future<StageResult> run(StageRequest request) async {
    final schema = request.outputSchema;
    final temp = await Directory.systemTemp.createTemp('ritual_codex_');
    try {
      final schemaFile = schema == null
          ? null
          : (File(pathlib.join(temp.path, 'schema.json'))
              ..writeAsStringSync(jsonEncode(schema)));
      return await runAgentProcess(
        request,
        executable,
        codexArguments(request, model: model, schemaPath: schemaFile?.path),
        input: request.prompt,
        parse: (output) => parseCodexEvents(
          request.stage,
          output,
          expectsJson: schema != null,
        ),
      );
    } finally {
      await temp.delete(recursive: true);
    }
  }
}

/// The `codex exec` arguments for [request]. Values after `-c` are TOML, and a JSON string or
/// array of strings is also valid TOML.
List<String> codexArguments(
  StageRequest request, {
  String? model,
  String? schemaPath,
}) => [
  'exec',
  '--json',
  '--ephemeral',
  '--skip-git-repo-check',
  '--sandbox', request.stage.readOnly ? 'read-only' : 'workspace-write', //
  '-c', 'approval_policy="never"', //
  '-c', 'developer_instructions=${jsonEncode(request.role)}', //
  for (final server in request.mcpServers) ...[
    '-c',
    'mcp_servers.${server.name}.command=${jsonEncode(server.command)}',
    '-c',
    'mcp_servers.${server.name}.args=${jsonEncode(server.arguments)}',
  ],
  if (schemaPath != null) ...['--output-schema', schemaPath],
  if (model != null) ...['-m', model],
  '-',
];

/// Reads the JSON Lines `codex exec --json` prints: the last agent message is the answer, and
/// each finished turn adds its tokens.
StageResult parseCodexEvents(
  Stage stage,
  AgentOutput output, {
  bool expectsJson = false,
}) {
  final run = _CodexRun();
  for (final line in const LineSplitter().convert(output.stdout)) {
    run.read(line);
  }
  final failure =
      run.failure ??
      switch (output.exitCode) {
        0 when run.turns > 0 => null,
        _ =>
          'no result from the agent (exit ${output.exitCode}): '
              '${output.stderr.trim()}',
      };
  if (failure != null) {
    return StageResult(
      stage: stage,
      outcome: StageOutcome.failed,
      text: run.text,
      usage: run.usage,
      error: failure,
    );
  }
  return _answer(stage, run.text, run.usage, expectsJson: expectsJson);
}

/// A completed stage whose final message is [text]; when [expectsJson], the message must be
/// the JSON answer, or the stage failed.
StageResult _answer(
  Stage stage,
  String text,
  StageUsage usage, {
  required bool expectsJson,
}) {
  Object? answer;
  if (expectsJson) {
    try {
      answer = jsonDecode(text);
    } on FormatException {
      return StageResult(
        stage: stage,
        outcome: StageOutcome.failed,
        text: text,
        usage: usage,
        error: 'the answer is not the JSON the stage asked for',
      );
    }
  }
  return StageResult(
    stage: stage,
    outcome: StageOutcome.completed,
    output: answer,
    text: text,
    usage: usage,
  );
}

class _CodexRun {
  String text = '';
  String? failure;
  int turns = 0;
  int input = 0;
  int cached = 0;
  int output = 0;

  /// Cached input is part of Codex's input count; Ritual records it apart, as for Claude.
  StageUsage get usage => StageUsage(
    inputTokens: input - cached,
    outputTokens: output,
    cacheReadTokens: cached,
    turns: turns,
  );

  void read(String line) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      return;
    }
    switch (event) {
      case {
        'type': 'item.completed',
        'item': {'type': 'agent_message', 'text': final String message},
      }:
        text = message;
      case {'type': 'turn.completed', 'usage': final Map<String, Object?> used}:
        turns++;
        // An error Codex recovered from (a dropped stream it retried) is not a failure.
        failure = null;
        input += _count(used['input_tokens']);
        cached += _count(used['cached_input_tokens']);
        output += _count(used['output_tokens']);
      case {'type': 'turn.failed', 'error': {'message': final String message}}:
        failure = message;
      case {'type': 'turn.failed'}:
        failure = 'the turn failed';
      case {'type': 'error', 'message': final String message}:
        failure = message;
    }
  }
}

int _count(Object? tokens) => tokens is int ? tokens : 0;

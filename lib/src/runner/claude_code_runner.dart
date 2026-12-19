import 'dart:convert';

import 'package:ritual_cli/src/runner/agent_process.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// Runs a stage as `claude -p` (flags verified in spike S3). The prompt goes in on stdin, so
/// large context packs never hit argument-length limits.
class ClaudeCodeRunner implements AgentRunner {
  const ClaudeCodeRunner({this.executable = 'claude', this.model});

  final String executable;

  /// Null uses Claude Code's default model.
  final String? model;

  @override
  Future<StageResult> run(StageRequest request) => runAgentProcess(
    request,
    executable,
    claudeArguments(request, model: model),
    input: request.prompt,
    parse: (output) => parseClaudeResult(
      request.stage,
      output.stdout,
      stderr: output.stderr,
      exitCode: output.exitCode,
    ),
  );
}

/// Tools a stage may use without asking (headless runs deny everything else).
List<String> _allowedTools(Stage stage) => [
  'Read', 'Glob', 'Grep', 'mcp__ritual', 'mcp__dart', //
  if (!stage.readOnly) ...[
    'Edit',
    'Write',
    'Bash(dart:*)',
    'Bash(flutter:*)',
    'Bash(fvm:*)',
    'Bash(dart_frog:*)',
    'Bash(serverpod:*)',
  ],
];

/// Tools a stage must never use: sub-agents (single-level only), the web, git, and edits for
/// read-only stages.
List<String> _disallowedTools(Stage stage) => [
  'Task', 'WebFetch', 'WebSearch', 'Bash(git:*)', //
  if (stage.readOnly) ...['Edit', 'Write', 'NotebookEdit', 'Bash'],
];

/// The `claude` arguments for [request]: headless JSON output, the stage's tool boundary, the
/// spend cap, and isolation from the user's own settings, hooks and MCP servers.
List<String> claudeArguments(StageRequest request, {String? model}) {
  final schema = request.outputSchema;
  return [
    '-p',
    '--output-format', 'json', //
    '--append-system-prompt', request.role, //
    '--setting-sources', 'project', //
    '--strict-mcp-config',
    '--no-session-persistence',
    '--max-budget-usd', '${request.budgetUsd}', //
    '--allowedTools', _allowedTools(request.stage).join(','), //
    '--disallowedTools', _disallowedTools(request.stage).join(','), //
    if (schema != null) ...['--json-schema', jsonEncode(schema)],
    if (request.mcpServers.isNotEmpty) ...[
      '--mcp-config',
      mcpConfigJson(request.mcpServers),
    ],
    if (model != null) ...['--model', model],
  ];
}

/// Reads the result object `claude -p --output-format json` prints. Output that isn't one is a
/// crash: the stage failed with stderr as the reason.
StageResult parseClaudeResult(
  Stage stage,
  String stdout, {
  String stderr = '',
  int exitCode = 0,
}) {
  final Object? decoded;
  try {
    decoded = jsonDecode(stdout.trim());
  } on FormatException {
    return StageResult(
      stage: stage,
      outcome: StageOutcome.failed,
      error: 'no result from the agent (exit $exitCode): ${stderr.trim()}',
    );
  }
  if (decoded case {'type': 'result', 'subtype': final String subtype}) {
    final result = decoded as Map<String, Object?>;
    final text = switch (result['result']) {
      final String text => text,
      _ => '',
    };
    // A usage limit or API error arrives as a "success" flagged is_error, its message as the text.
    final refused = subtype == 'success' && result['is_error'] == true;
    final outcome = switch (subtype) {
      'success' when refused => StageOutcome.failed,
      'success' => StageOutcome.completed,
      'error_max_budget_usd' => StageOutcome.budgetExceeded,
      'error_max_turns' => StageOutcome.maxTurns,
      _ => StageOutcome.failed,
    };
    return StageResult(
      stage: stage,
      outcome: outcome,
      output: result['structured_output'],
      text: text,
      usage: _usage(result),
      permissionDenials: _denials(result['permission_denials']),
      error: switch (outcome) {
        StageOutcome.completed => '',
        _ when refused => text,
        _ => _errors(result, subtype),
      },
    );
  }
  return StageResult(
    stage: stage,
    outcome: StageOutcome.failed,
    error: 'unexpected agent output (exit $exitCode)',
  );
}

/// Summed over `modelUsage`: the top-level `usage` misses small-model calls and is zero when
/// the budget trips.
StageUsage _usage(Map<String, Object?> result) {
  final models = switch (result['modelUsage']) {
    final Map<String, Object?> byModel => byModel.values,
    _ => const <Object?>[],
  };
  int sum(String key) => models.fold(
    0,
    (total, model) =>
        total +
        switch (model) {
          final Map<String, Object?> counts => switch (counts[key]) {
            final int tokens => tokens,
            _ => 0,
          },
          _ => 0,
        },
  );
  return StageUsage(
    inputTokens: sum('inputTokens'),
    outputTokens: sum('outputTokens'),
    cacheReadTokens: sum('cacheReadInputTokens'),
    cacheCreationTokens: sum('cacheCreationInputTokens'),
    costUsd: switch (result['total_cost_usd']) {
      final num cost => cost.toDouble(),
      _ => 0,
    },
    turns: switch (result['num_turns']) {
      final int turns => turns,
      _ => 0,
    },
  );
}

List<String> _denials(Object? denials) => [
  if (denials is List)
    for (final denial in denials)
      if (denial case {'tool_name': final String tool}) tool,
];

String _errors(Map<String, Object?> result, String subtype) =>
    switch (result['errors']) {
      final List<Object?> errors when errors.isNotEmpty => errors.join('; '),
      _ => subtype,
    };

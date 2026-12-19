import 'dart:convert';
import 'dart:io';

/// The four LLM roles (ARCHITECTURE §5), each with its own tool boundary.
enum Stage {
  plan(readOnly: true),
  implement(readOnly: false),
  repair(readOnly: false),
  review(readOnly: true);

  const Stage({required this.readOnly});

  /// Planner and reviewer may not edit; each runner turns this into its agent's own tool rules.
  final bool readOnly;
}

/// An MCP server a stage gets.
class McpServer {
  const McpServer(this.name, this.command, [this.arguments = const []]);

  final String name;
  final String command;
  final List<String> arguments;

  Map<String, Object?> toJson() => {'command': command, 'args': arguments};
}

/// The `--mcp-config` JSON for [servers].
String mcpConfigJson(List<McpServer> servers) => jsonEncode({
  'mcpServers': {for (final server in servers) server.name: server.toJson()},
});

/// One stage invocation: what the agent is told, where it runs, and its limits.
class StageRequest {
  const StageRequest({
    required this.stage,
    required this.prompt,
    required this.role,
    required this.workingDirectory,
    required this.budgetUsd,
    this.timeLimit,
    this.outputSchema,
    this.mcpServers = const [],
    this.abort,
  });

  final Stage stage;

  /// The task text: contract, context pack, plan or digest.
  final String prompt;

  /// The stage's role instructions, appended to the system prompt.
  final String role;
  final Directory workingDirectory;

  /// Hard spend cap for this stage, for agents that report cost (Claude Code).
  final double budgetUsd;

  /// The run time left; the stage is stopped when it runs out. Null: no limit.
  final Duration? timeLimit;

  /// JSON schema the final answer must match (plan, review); null for edit stages.
  final Map<String, Object?>? outputSchema;
  final List<McpServer> mcpServers;

  /// Completes if the user interrupts the run; active agent processes are killed immediately.
  final Future<void>? abort;

  StageRequest withAbort(Future<void>? abort) => StageRequest(
    stage: stage,
    prompt: prompt,
    role: role,
    workingDirectory: workingDirectory,
    budgetUsd: budgetUsd,
    timeLimit: timeLimit,
    outputSchema: outputSchema,
    mcpServers: mcpServers,
    abort: abort,
  );
}

/// How a stage ended.
enum StageOutcome {
  completed('completed'),
  budgetExceeded('budget_exceeded'),
  maxTurns('max_turns'),
  failed('failed');

  const StageOutcome(this.id);
  final String id;
}

/// Tokens and cost of one stage, summed over every model it used.
class StageUsage {
  factory StageUsage.fromJson(Map<String, Object?> json) => StageUsage(
    inputTokens: json['input_tokens']! as int,
    outputTokens: json['output_tokens']! as int,
    cacheReadTokens: json['cache_read_tokens']! as int,
    cacheCreationTokens: json['cache_creation_tokens']! as int,
    costUsd: (json['cost_usd']! as num).toDouble(),
    turns: json['turns']! as int,
  );

  const StageUsage({
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cacheReadTokens = 0,
    this.cacheCreationTokens = 0,
    this.costUsd = 0,
    this.turns = 0,
  });

  final int inputTokens;
  final int outputTokens;
  final int cacheReadTokens;
  final int cacheCreationTokens;
  final double costUsd;
  final int turns;

  Map<String, Object?> toJson() => {
    'input_tokens': inputTokens,
    'output_tokens': outputTokens,
    'cache_read_tokens': cacheReadTokens,
    'cache_creation_tokens': cacheCreationTokens,
    'cost_usd': costUsd,
    'turns': turns,
  };
}

/// What a stage produced, with its usage for the bundle.
class StageResult {
  /// Reads what [toJson] wrote, for a resumed run's bundle.
  factory StageResult.fromJson(Map<String, Object?> json) => StageResult(
    stage: Stage.values.byName(json['stage']! as String),
    outcome: StageOutcome.values.firstWhere(
      (outcome) => outcome.id == json['outcome'],
    ),
    output: json['output'],
    text: json['text'] as String? ?? '',
    usage: StageUsage.fromJson(json['usage']! as Map<String, Object?>),
    permissionDenials: [
      ...(json['permission_denials']! as List).cast<String>(),
    ],
    error: json['error'] as String? ?? '',
  );

  const StageResult({
    required this.stage,
    required this.outcome,
    this.output,
    this.text = '',
    this.usage = const StageUsage(),
    this.permissionDenials = const [],
    this.error = '',
  });

  final Stage stage;
  final StageOutcome outcome;

  /// The schema-checked answer (plan, findings); null for edit stages or on failure.
  final Object? output;

  /// The agent's final message.
  final String text;
  final StageUsage usage;

  /// Tools the agent tried that the stage boundary refused.
  final List<String> permissionDenials;

  /// Why the stage did not complete.
  final String error;

  Map<String, Object?> toJson() => {
    'stage': stage.name,
    'outcome': outcome.id,
    'output': ?output,
    if (text.isNotEmpty) 'text': text,
    'usage': usage.toJson(),
    'permission_denials': permissionDenials,
    if (error.isNotEmpty) 'error': error,
  };
}

/// The one deliberate seam (ARCHITECTURE §3.7): the external agent process, swapped for a fake
/// in tests and for other CLIs later.
abstract interface class AgentRunner {
  Future<StageResult> run(StageRequest request);
}

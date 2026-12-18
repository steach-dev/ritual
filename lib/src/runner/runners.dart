import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/runner/antigravity_runner.dart';
import 'package:ritual_cli/src/runner/claude_code_runner.dart';
import 'package:ritual_cli/src/runner/codex_runner.dart';
import 'package:ritual_cli/src/runner/runner.dart';

/// The runner for the project's `runner` settings; [executable] overrides the agent's program.
AgentRunner agentRunner(RunnerConfig config, {String? executable}) {
  final program = executable ?? config.kind.executable;
  return switch (config.kind) {
    RunnerKind.claudeCode => ClaudeCodeRunner(
      executable: program,
      model: config.model,
    ),
    RunnerKind.codex => CodexRunner(executable: program, model: config.model),
    RunnerKind.antigravity => AntigravityRunner(
      executable: program,
      model: config.model,
    ),
  };
}

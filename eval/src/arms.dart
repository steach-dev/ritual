import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/orchestrator.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/run/stage_prompts.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:ritual_cli/src/verify/verify.dart';

import 'eval_task.dart';

/// The compared setups (PLAN §4.2): A baseline, B Ritual, C ablations of B.
enum Arm {
  baseline('A', 'plain agent, one session, told to run the tests'),
  ritual('B', 'Ritual, full run'),
  noReview('C1', 'Ritual without the review stage'),
  noSkills('C2', 'Ritual without skills'),
  noReuse('C3', 'Ritual without the reuse gate'),
  singleSession(
    'C4',
    'one Ritual-equipped session, gates judged once, no repair',
  );

  const Arm(this.id, this.description);

  final String id;
  final String description;

  /// The component this ablation removes, for the keep/cut table; null for A and B.
  String? get removes => switch (this) {
    noReview => 'reviewer',
    noSkills => 'skills',
    noReuse => 'reuse gate',
    singleSession => 'staged orchestration',
    baseline || ritual => null,
  };
}

/// Run outcome as each arm reports it: Ritual's status, or the baseline agent's own claim.
enum ArmStatus { green, blocked, aborted, done, failed }

/// What an arm left behind: the tree to judge, the base it is measured against, its own verdict.
class ArmResult {
  const ArmResult({
    required this.tree,
    required this.base,
    required this.status,
    required this.usage,
    this.repairRounds = 0,
  });

  final Directory tree;
  final String base;
  final ArmStatus status;
  final StageUsage usage;
  final int repairRounds;
}

const _baselineRole = '''
You are a senior Dart and Flutter engineer. Implement the task below in the project in the
current directory so every acceptance criterion holds. Add tests named after each criterion id
("A1: ..."), run the project's tests (dart test or flutter test) and make them pass. Stay inside
the contract scope. Do not run git.''';

/// Runs [arm] on [task] in [workspace] (from `prepareWorkspace`) with [runner].
Future<ArmResult> runArm(
  Arm arm,
  EvalTask task,
  Directory workspace,
  AgentRunner runner,
) async {
  final base = (await Process.run('git', [
    'rev-parse',
    'HEAD',
  ], workingDirectory: workspace.path)).stdout.toString().trim();
  final project = openProject(workspace);
  final contract = loadContract(project, task.id);
  final budget = project.config.budgets.runUsd;
  return switch (arm) {
    Arm.baseline => _single(
      runner,
      workspace,
      base,
      StageRequest(
        stage: Stage.implement,
        prompt: '# Contract\n\n```yaml\n${contractToYaml(contract)}```',
        role: _baselineRole,
        workingDirectory: workspace,
        budgetUsd: budget,
      ),
      judged: null,
    ),
    Arm.singleSession => _single(
      runner,
      workspace,
      base,
      StageRequest(
        stage: Stage.implement,
        prompt: implementPrompt(
          contract,
          null,
          buildPack(project, contract.goal).toMarkdown(),
          await _skills(project),
        ),
        role: implementerRole,
        workingDirectory: workspace,
        budgetUsd: budget,
        mcpServers: stageMcpServers(workspace, Toolchain.resolve(workspace)),
      ),
      judged: contract,
    ),
    _ => _ritual(arm, task, workspace, base, runner),
  };
}

Future<List<Skill>> _skills(OpenProject project) async => selectSkills(
  project.profile,
  Stage.implement,
  shipped: loadSkills(await shippedSkillsDir()).skills,
);

/// One agent session in [workspace]; with [judged], Ritual's gates decide green or blocked once.
Future<ArmResult> _single(
  AgentRunner runner,
  Directory workspace,
  String base,
  StageRequest request, {
  required Contract? judged,
}) async {
  final result = await runner.run(request);
  final completed = result.outcome == StageOutcome.completed;
  final ArmStatus status;
  if (judged == null) {
    status = completed ? ArmStatus.done : ArmStatus.failed;
  } else {
    final gates = await runGatesOn(
      openProject(workspace),
      base: base,
      options: GateRunOptions(contract: judged),
    );
    final blocked = gates.any(
      (gate) => gate.verdict == Verdict.fail && gate.gate.blocking,
    );
    status = completed && !blocked ? ArmStatus.green : ArmStatus.blocked;
  }
  return ArmResult(
    tree: workspace,
    base: base,
    status: status,
    usage: result.usage,
  );
}

Future<ArmResult> _ritual(
  Arm arm,
  EvalTask task,
  Directory workspace,
  String base,
  AgentRunner runner,
) async {
  if (arm == Arm.noReuse) _dropReuseGate(workspace, task.id);
  final state = await Orchestrator(
    runner: runner,
    root: workspace,
    task: task.id,
    options: RunOptions(
      review: arm != Arm.noReview,
      skills: arm != Arm.noSkills,
    ),
  ).run();
  return ArmResult(
    tree: Directory(pathlib.join(workspace.path, '.ritual', 'wt')),
    base: base,
    status: switch (state.status) {
      RunStatus.green => ArmStatus.green,
      RunStatus.aborted => ArmStatus.aborted,
      RunStatus.blocked || RunStatus.running => ArmStatus.blocked,
    },
    usage: sumUsage([for (final stage in state.stages) stage.usage]),
    repairRounds: state.repairRounds,
  );
}

/// Rewrites the task's contract to run every gate but G10.
void _dropReuseGate(Directory workspace, String id) {
  final file = contractFile(workspace, id);
  final contract =
      (parseContract(file.readAsStringSync()) as ContractParsed).contract;
  file.writeAsStringSync(
    contractToYaml(
      Contract(
        id: contract.id,
        kind: contract.kind,
        goal: contract.goal,
        acceptance: contract.acceptance,
        scope: contract.scope,
        uiTargets: contract.uiTargets,
        probes: contract.probes,
        httpProbes: contract.httpProbes,
        gates: [
          for (final gate in contract.gates ?? GateId.values)
            if (gate != GateId.reuse) gate,
        ],
        repairRounds: contract.repairRounds,
      ),
    ),
  );
}

StageUsage sumUsage(List<StageUsage> usages) => StageUsage(
  inputTokens: usages.fold(0, (sum, usage) => sum + usage.inputTokens),
  outputTokens: usages.fold(0, (sum, usage) => sum + usage.outputTokens),
  cacheReadTokens: usages.fold(0, (sum, usage) => sum + usage.cacheReadTokens),
  cacheCreationTokens: usages.fold(
    0,
    (sum, usage) => sum + usage.cacheCreationTokens,
  ),
  costUsd: usages.fold(0, (sum, usage) => sum + usage.costUsd),
  turns: usages.fold(0, (sum, usage) => sum + usage.turns),
);

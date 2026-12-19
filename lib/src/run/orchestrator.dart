import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/live_gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/bundle.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/run/stage_prompts.dart';
import 'package:ritual_cli/src/run/worktree.dart';
import 'package:ritual_cli/src/runner/plan.dart';
import 'package:ritual_cli/src/runner/review.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:ritual_cli/src/verify/verify.dart';

const _noInputExitCode = 66; // EX_NOINPUT

/// Set by Ctrl-C; kills any active agent subprocess and stops the run as `aborted`.
class AbortSignal {
  final _completer = Completer<void>();

  bool get requested => _completer.isCompleted;
  set requested(bool value) {
    if (value && !_completer.isCompleted) _completer.complete();
  }

  /// Completes as soon as [requested] is set to true.
  Future<void> get onAbort => _completer.future;
}

/// Parts of a run the eval switches off to measure what they add (PLAN §4.2 ablations); a
/// normal run keeps both.
class RunOptions {
  const RunOptions({this.review = true, this.skills = true, this.onProgress});

  final bool review;
  final bool skills;
  final void Function(String message)? onProgress;
}

/// `ritual run <task>`: the state machine of ARCHITECTURE §4.3 (plan → implement → gates →
/// repair* → finish), with its breakers. Code decides every transition; the [runner] only plans
/// and edits.
class Orchestrator {
  Orchestrator({
    required this.runner,
    required this.root,
    required this.task,
    AbortSignal? abort,
    this.options = const RunOptions(),
  }) : abort = abort ?? AbortSignal();

  final AgentRunner runner;
  final Directory root;
  final String task;
  final AbortSignal abort;
  final RunOptions options;

  /// Runs [task] from [base], or continues its saved run when [resume] is set. Returns the final
  /// state (also saved); exceptions from the runner propagate, leaving the last saved step.
  Future<RunState> run({String base = 'HEAD', bool resume = false}) async {
    final project = openProject(root);
    final contract = loadContract(project, task);
    final saved = resume ? RunState.load(root, task) : null;
    if (resume && saved == null) {
      throw ProjectUnavailable('No run of $task to resume.', _noInputExitCode);
    }
    final state =
        saved ??
        RunState(
          task: task,
          base: await resolveCommit(root, base),
          run: nextRun(root, task),
        );
    if (saved != null) {
      state
        ..status = RunStatus.running
        ..reason = '';
    }
    final worktree = await prepareWorktree(root, state, fresh: saved == null);
    final session = _Session(
      this,
      contract,
      state,
      worktree,
      rootConfig: project.config,
      shipped: loadSkills(await shippedSkillsDir()).skills,
    );
    await session.loop();
    writeBundle(root, state, contract, (
      stat: await diffStat(worktree, state.base),
      patch: await diffAgainst(worktree, state.base, limit: 1 << 30),
    ), screenshot: File(pathlib.join(worktree.path, liveScreenshotPath)));
    return state;
  }
}

/// One invocation's working set: the contract, the state, the worktree, and caches.
class _Session {
  _Session(
    this.orchestrator,
    this.contract,
    this.state,
    this.worktree, {
    required RitualConfig rootConfig,
    required this.shipped,
  }) : _rootConfig = rootConfig;

  final Orchestrator orchestrator;
  final Contract contract;
  final RunState state;
  final Directory worktree;
  final Map<String, Skill> shipped;
  final RitualConfig _rootConfig;
  final _started = DateTime.now();
  late final _elapsedBefore = state.elapsed;
  AnalyzerBaseline? _baseline;

  Budgets get _budgets => _rootConfig.budgets;
  Directory get _root => orchestrator.root;
  OpenProject get _project =>
      openProject(worktree, configOverride: _rootConfig);

  Future<void> loop() async {
    while (state.status == RunStatus.running) {
      final stop = _breaker();
      if (stop != null) {
        _stop(stop.status, stop.reason);
      } else {
        await _step();
      }
      state
        ..elapsed = _elapsedBefore + DateTime.now().difference(_started)
        ..save(_root);
    }
  }

  ({RunStatus status, String reason})? _breaker() {
    final budgets = _budgets;
    if (orchestrator.abort.requested) {
      return (status: RunStatus.aborted, reason: 'interrupted');
    }
    if (state.spentUsd >= budgets.runUsd) {
      return (
        status: RunStatus.blocked,
        reason:
            'run budget spent: \$${state.spentUsd.toStringAsFixed(2)} of '
            '\$${budgets.runUsd}',
      );
    }
    if (DateTime.now().difference(_started).inMinutes >= budgets.runMinutes) {
      return (
        status: RunStatus.blocked,
        reason: 'run time over ${budgets.runMinutes} minutes',
      );
    }
    return null;
  }

  Future<void> _step() async {
    switch (state.step) {
      case RunStep.plan:
        await _plan();
      case RunStep.implement:
        await _edit(Stage.implement);
      case RunStep.repair:
        await _edit(Stage.repair);
      case RunStep.gates:
        await _gates();
      case RunStep.review:
        await _review();
      case RunStep.finish:
        await commitAll(worktree, _commitMessage());
        state
          ..step = RunStep.done
          ..status = RunStatus.green;
      case RunStep.done:
        state.status = RunStatus.green;
    }
  }

  void _stop(RunStatus status, String reason) => state
    ..status = status
    ..reason = reason;

  List<Skill> _skills(Stage stage) {
    if (!orchestrator.options.skills) return const [];
    final project = _project;
    return selectSkills(
      project.profile,
      stage,
      shipped: shipped,
      project: loadSkills(Directory('${_root.path}/$projectSkillsPath')).skills,
      frameworkOverrides: project.config.frameworkOverrides,
    );
  }

  List<McpServer> get _mcp =>
      stageMcpServers(worktree, Toolchain.resolve(worktree));

  double get _remainingUsd => _budgets.runUsd - state.spentUsd;

  Duration get _remainingTime =>
      Duration(minutes: _budgets.runMinutes) -
      (_elapsedBefore + DateTime.now().difference(_started));

  /// Runs one stage and records it; null when it must be retried or the run stopped. The caller
  /// resets [RunState.stageFailures] once it accepts the output.
  Future<StageResult?> _stage(StageRequest request) async {
    orchestrator.options.onProgress?.call('ritual run: ${request.stage.name}…');
    final result = await orchestrator.runner.run(
      request.withAbort(orchestrator.abort.onAbort),
    );
    state
      ..spentUsd += result.usage.costUsd
      ..stages = [...state.stages, result];
    switch (result.outcome) {
      case StageOutcome.completed:
        return result;
      case StageOutcome.budgetExceeded:
        _stop(RunStatus.blocked, '${request.stage.name} hit its budget');
      case StageOutcome.failed || StageOutcome.maxTurns:
        _failed(request.stage, result.error);
    }
    return null;
  }

  /// A stage crashed or answered unusably: retried once, then the run is blocked.
  void _failed(Stage stage, String? error) {
    state.stageFailures++;
    if (state.stageFailures >= 2) {
      _stop(RunStatus.blocked, '${stage.name} failed twice: $error');
    }
  }

  Future<void> _plan() async {
    final project = _project;
    final result = await _stage(
      planRequest(
        contract: contract,
        pack: planContext(
          buildPack(project, contract.goal).toMarkdown(),
          _skills(Stage.plan),
          state.planErrors,
        ),
        workingDirectory: worktree,
        budget: (usd: _remainingUsd, time: _remainingTime),
        mcpServers: _mcp,
      ),
    );
    if (result == null) return;
    state.stageFailures = 0;
    final (:plan, :errors) = parsePlan(result.output);
    final problems = plan == null
        ? errors
        : checkPlan(plan, contract, project.index);
    state.planAttempts++;
    if (problems.isEmpty) {
      state
        ..plan = result.output
        ..planErrors = const []
        ..step = RunStep.implement;
    } else if (state.planAttempts >= 2) {
      _stop(
        RunStatus.blocked,
        'plan invalid twice:\n- ${problems.join('\n- ')}',
      );
    } else {
      state.planErrors = problems;
    }
  }

  Future<void> _edit(Stage stage) async {
    final prompt = stage == Stage.implement
        ? implementPrompt(
            contract,
            state.plan,
            buildPack(_project, contract.goal).toMarkdown(),
            _skills(stage),
          )
        : repairPrompt(contract, state.plan, (
            diff: await diffAgainst(worktree, state.base),
            digest: state.digest,
          ), _skills(stage));
    final result = await _stage(
      StageRequest(
        stage: stage,
        prompt: prompt,
        role: stage == Stage.implement ? implementerRole : repairerRole,
        workingDirectory: worktree,
        budgetUsd: _remainingUsd,
        timeLimit: _remainingTime,
        mcpServers: _mcp,
      ),
    );
    if (result == null) return;
    if (stage == Stage.repair) state.repairRounds++;
    state
      ..stageFailures = 0
      ..step = RunStep.gates;
  }

  Future<void> _review() async {
    final result = await _stage(
      StageRequest(
        stage: Stage.review,
        prompt: reviewPrompt(contract, state.plan, (
          diff: await diffAgainst(worktree, state.base),
          gates: state.digest,
        ), _skills(Stage.review)),
        role: reviewerRole,
        workingDirectory: worktree,
        budgetUsd: _remainingUsd,
        timeLimit: _remainingTime,
        outputSchema: findingsSchema,
        mcpServers: _mcp,
      ),
    );
    if (result == null) return;
    final (:findings, :errors) = parseFindings(result.output);
    if (findings == null) {
      _failed(Stage.review, 'invalid findings: ${errors.join('; ')}');
      return;
    }
    final blocking = [
      for (final finding in findings)
        if (finding.severity == FindingSeverity.blocking) '- $finding',
    ];
    state
      ..stageFailures = 0
      ..findings = findings
      ..step = blocking.isEmpty ? RunStep.finish : RunStep.repair;
    if (blocking.isNotEmpty) {
      state.digest = 'Blocking review findings:\n${blocking.join('\n')}';
    }
  }

  Future<void> _gates() async {
    final project = _project;
    final report = TestReport();
    final results = await runGatesOn(
      project,
      base: state.base,
      options: GateRunOptions(
        contract: contract,
        loadBaseline: () async =>
            _baseline ??= await analyzerBaselineAt(project, state.base),
        report: report,
        fix: true,
      ),
    );
    state
      ..gates = [for (final result in results) GateRecord.of(result)]
      ..tests = {
        for (final criterion in contract.acceptance)
          ...report.evidence(criterion),
      }.toList();
    final failed = [
      for (final result in results)
        if (result.verdict == Verdict.fail && result.gate.blocking) result,
    ];
    if (failed.isEmpty) {
      // Reviewed once: after the review's repair round, green gates finish the run.
      state
        ..digest = VerifyReport(results).toText()
        ..step = state.findings == null && orchestrator.options.review
            ? RunStep.review
            : RunStep.finish;
      return;
    }
    state.digest = [for (final result in failed) result.detail].join('\n\n');
    final keys = fingerprint(results);
    final current = keys.isEmpty ? [state.digest] : keys;
    final earlier = state.fingerprints;
    state.fingerprints = [...earlier, current];
    final reason = _repairBreaker(earlier, current);
    if (reason == null) {
      state.step = RunStep.repair;
    } else {
      _stop(RunStatus.blocked, reason);
    }
  }

  /// Why repairing again is pointless: the same failures as last round, failures growing two
  /// rounds in a row, or the repair budget spent.
  String? _repairBreaker(List<List<String>> earlier, List<String> current) {
    final rounds = contract.repairRounds ?? _budgets.repairRounds;
    if (earlier.isNotEmpty && _same(earlier.last, current)) {
      return 'same failure twice:\n${state.digest}';
    }
    if (earlier.length >= 2 &&
        current.length > earlier.last.length &&
        earlier.last.length > earlier[earlier.length - 2].length) {
      return 'failures grew for two rounds:\n${state.digest}';
    }
    if (state.repairRounds >= rounds) {
      return 'repair rounds used up ($rounds):\n${state.digest}';
    }
    return null;
  }

  String _commitMessage() =>
      'ritual: ${contract.goal}\n\n'
      'Criteria: ${[for (final criterion in contract.acceptance) criterion.id].join(', ')}';
}

bool _same(List<String> left, List<String> right) =>
    left.length == right.length &&
    [
      for (final (index, key) in left.indexed) key == right[index],
    ].every((equal) => equal);

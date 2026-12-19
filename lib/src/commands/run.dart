import 'dart:async';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/bundle.dart';
import 'package:ritual_cli/src/run/orchestrator.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/runner/runners.dart';
import 'package:ritual_cli/src/skills/skill.dart';

const _abortedExitCode = 130; // 128 + SIGINT

/// `ritual run <task>`: plan, implement and repair the task in a worktree until the gates are
/// green or a breaker stops it. Exit 0 green, 1 blocked, 130 interrupted.
class RunCommand extends Command<int> with ProjectOption {
  RunCommand({
    AgentRunner? runner,
    String? executable,
    StringSink? out,
    StringSink? err,
  }) : _runner = runner,
       _executable = executable,
       _out = out ?? stdout,
       _err = err ?? stderr {
    addProjectOption();
    argParser
      ..addOption(
        'base',
        defaultsTo: 'HEAD',
        help: 'Git ref the run branches from.',
      )
      ..addFlag(
        'resume',
        negatable: false,
        help: 'Continue the saved run from its last finished step.',
      );
  }

  /// Null runs stages with the agent `runner.kind` in ritual.yaml names, started as
  /// [_executable] when that is given.
  final AgentRunner? _runner;
  final String? _executable;
  final StringSink _out;
  final StringSink _err;

  @override
  final name = 'run';
  @override
  final description = 'Run a task autonomously until its gates are green.';
  @override
  String get invocation => 'ritual run <task> [--resume]';

  @override
  Future<int> run() async {
    final rest = argResults!.rest;
    if (rest.length != 1) usageException('Give exactly one task id.');
    for (final error in loadSkills(
      Directory('${projectRoot.path}/$projectSkillsPath'),
    ).errors) {
      _err.writeln('Skill not loaded: $projectSkillsPath/$error');
    }
    final abort = AbortSignal();
    final interrupts = ProcessSignal.sigint.watch().listen(
      (_) => abort.requested = true,
    );
    try {
      final showProgress = _err == stderr && stderr.hasTerminal;
      final state =
          await Orchestrator(
            runner:
                _runner ??
                agentRunner(
                  openProject(projectRoot).config.runner,
                  executable: _executable,
                ),
            root: projectRoot,
            task: rest.single,
            abort: abort,
            options: RunOptions(onProgress: showProgress ? _err.writeln : null),
          ).run(
            base: argResults!.option('base')!,
            resume: argResults!.flag('resume'),
          );
      _out.writeln(_summary(state));
      return switch (state.status) {
        RunStatus.green => 0,
        RunStatus.aborted => _abortedExitCode,
        RunStatus.blocked || RunStatus.running => 1,
      };
    } on ProjectUnavailable catch (error) {
      _err.writeln(error.message);
      return error.exitCode;
    } finally {
      unawaited(interrupts.cancel());
    }
  }

  String _summary(RunState state) => [
    '${state.task}: ${state.status.name}',
    if (state.reason.isNotEmpty) state.reason,
    'branch: ${state.branch}',
    'worktree: ${projectRoot.path}/.ritual/wt',
    'bundle: ${bundleDir(projectRoot, state).path}/bundle.md',
    'cost: \$${state.spentUsd.toStringAsFixed(2)}',
  ].join('\n');
}

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/project_option.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/intake/intake.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/run/stage_prompts.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// Exit codes (sysexits): an invalid contract, a missing one, one that already exists.
const _invalidExitCode = 65;
const _missingExitCode = 66;
const _existsExitCode = 73;
const _unavailableExitCode = 69;

/// `ritual task new|check|revise`: write, validate and amend task contracts (ARCHITECTURE §3.5).
/// `task new --agent` starts the agent `runner.kind` names, as [agentExecutable] when given.
class TaskCommand extends Command<int> {
  TaskCommand({StringSink? out, StringSink? err, String? agentExecutable}) {
    final sinks = (out: out ?? stdout, err: err ?? stderr);
    addSubcommand(_NewCommand(sinks, agentExecutable));
    addSubcommand(_CheckCommand(sinks));
    addSubcommand(_ReviseCommand(sinks));
  }

  @override
  final name = 'task';
  @override
  final description = 'Create, check or revise a task contract.';
}

typedef _Sinks = ({StringSink out, StringSink err});

/// Shared by the subcommands: `--project`, the contract file, and project errors as exit codes.
abstract class _TaskSubcommand extends Command<int> with ProjectOption {
  _TaskSubcommand(this.sinks) {
    addProjectOption();
  }

  final _Sinks sinks;

  /// The positional arguments: the task id, then free text.
  ({String id, String text}) get idAndText {
    final rest = argResults!.rest;
    if (rest.isEmpty) usageException('Give a task id.');
    return (id: rest.first, text: rest.skip(1).join(' ').trim());
  }

  /// Validates the contract for [id] and prints the outcome; returns its exit code.
  int report(String id) {
    final file = contractFile(projectRoot, id);
    if (!file.existsSync()) {
      sinks.err.writeln('No contract at ${file.path}.');
      return _missingExitCode;
    }
    final OpenProject project;
    try {
      project = openProject(projectRoot);
    } on ProjectUnavailable catch (error) {
      sinks.err.writeln(error.message);
      return error.exitCode;
    }
    final errors = checkContractText(file.readAsStringSync(), project).errors;
    if (errors.isEmpty) {
      sinks.out.writeln('Contract $id is valid.');
      return 0;
    }
    sinks.err.writeln('Contract $id has ${errors.length} problem(s):');
    for (final error in errors) {
      sinks.err.writeln('  $error');
    }
    return _invalidExitCode;
  }
}

class _NewCommand extends _TaskSubcommand {
  _NewCommand(super.sinks, this._executable) {
    argParser
      ..addOption(
        'kind',
        allowed: [for (final kind in TaskKind.values) kind.name],
        defaultsTo: TaskKind.feature.name,
      )
      ..addFlag(
        'agent',
        negatable: false,
        help:
            'Write the contract with your agent (runner.kind in ritual.yaml) '
            'and the ritual-intake skill.',
      );
  }

  final String? _executable;

  @override
  final name = 'new';
  @override
  final description = 'Write a draft contract for a goal.';
  @override
  String get invocation =>
      'ritual task new <id> "<goal>" [--kind fix] [--agent]';

  @override
  Future<int> run() async {
    final (:id, text: goal) = idAndText;
    if (!isTaskId(id)) {
      usageException('Task ids use lowercase letters, digits and hyphens.');
    }
    if (goal.isEmpty) usageException('Give a goal.');
    final file = contractFile(projectRoot, id);
    if (file.existsSync()) {
      sinks.err.writeln('${file.path} exists; use `ritual task revise $id`.');
      return _existsExitCode;
    }
    if (argResults!.flag('agent')) return _intake(id, goal);
    final kind = TaskKind.values.byName(argResults!.option('kind')!);
    file
      ..createSync(recursive: true)
      ..writeAsStringSync(
        contractToYaml(Contract(id: id, kind: kind, goal: goal)),
      );
    sinks.out
      ..writeln('Wrote draft ${file.path}.')
      ..writeln(
        'Add acceptance criteria and scope, then run `ritual task check $id`.',
      );
    return 0;
  }

  /// Runs the intake agent in this terminal, then checks the contract it wrote.
  Future<int> _intake(String id, String goal) async {
    final RunnerKind agent;
    try {
      agent = openProject(projectRoot).config.runner.kind;
    } on ProjectUnavailable catch (error) {
      sinks.err.writeln(error.message);
      return error.exitCode;
    }
    final executable = _executable ?? agent.executable;
    final arguments = intakeArguments(
      agent,
      skill: await intakeSkill(),
      id: id,
      goal: goal,
      mcpServers: stageMcpServers(projectRoot, Toolchain.resolve(projectRoot)),
    );
    try {
      final agent = await Process.start(
        executable,
        arguments,
        workingDirectory: projectRoot.path,
        mode: ProcessStartMode.inheritStdio,
      );
      await agent.exitCode;
    } on ProcessException catch (error) {
      sinks.err.writeln('Could not start $executable: ${error.message}');
      return _unavailableExitCode;
    }
    return report(id);
  }
}

class _CheckCommand extends _TaskSubcommand {
  _CheckCommand(super.sinks);

  @override
  final name = 'check';
  @override
  final description = 'Validate a contract against the project.';
  @override
  String get invocation => 'ritual task check <id>';

  @override
  int run() => report(idAndText.id);
}

class _ReviseCommand extends _TaskSubcommand {
  _ReviseCommand(super.sinks);

  @override
  final name = 'revise';
  @override
  final description = 'Append reviewer feedback to a contract as a note.';
  @override
  String get invocation => 'ritual task revise <id> "<feedback>"';

  @override
  int run() {
    final (:id, text: feedback) = idAndText;
    if (feedback.isEmpty) usageException('Give the feedback.');
    final file = contractFile(projectRoot, id);
    if (!file.existsSync()) {
      sinks.err.writeln('No contract at ${file.path}.');
      return _missingExitCode;
    }
    switch (parseContract(file.readAsStringSync())) {
      case ContractInvalid(:final errors):
        sinks.err.writeln('Fix the contract first:');
        for (final error in errors) {
          sinks.err.writeln('  $error');
        }
        return _invalidExitCode;
      case ContractParsed(:final contract):
        file.writeAsStringSync(contractToYaml(contract.withNote(feedback)));
        sinks.out.writeln('Added the feedback to ${file.path}.');
        return report(id);
    }
  }
}

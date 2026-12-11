import 'dart:io';

import 'package:args/command_runner.dart';

import 'package:ritual/src/commands/agent_commands.dart';
import 'package:ritual/src/commands/doctor.dart';
import 'package:ritual/src/commands/index_commands.dart';
import 'package:ritual/src/commands/init.dart';
import 'package:ritual/src/commands/task.dart';
import 'package:ritual/src/commands/verify.dart';

/// Exit code for commands whose implementation hasn't landed yet (EX_SOFTWARE).
const notImplementedExitCode = 70;

/// Builds the `ritual` command tree. Commands are stubs until their feature lands
/// (see feature_list.json); each reports which feature implements it.
CommandRunner<int> buildCli() {
  final runner =
      CommandRunner<int>(
          'ritual',
          'AI development harness for Dart and Flutter.',
        )
        ..addCommand(DoctorCommand())
        ..addCommand(ContextCommand())
        ..addCommand(McpCommand())
        ..addCommand(InitCommand())
        ..addCommand(IndexCommand())
        ..addCommand(FindCommand())
        ..addCommand(TaskCommand())
        ..addCommand(VerifyCommand());
  const stubs = {
    'run': (
      'Run a task autonomously and write a verification bundle.',
      'feat-015',
    ),
  };
  for (final MapEntry(key: name, value: (description, feature))
      in stubs.entries) {
    runner.addCommand(_StubCommand(name, description, feature));
  }
  return runner;
}

class _StubCommand extends Command<int> {
  _StubCommand(this.name, this.description, this.feature);

  @override
  final String name;
  @override
  final String description;
  final String feature;

  @override
  int run() {
    stdout.writeln('`ritual $name` is not implemented yet ($feature).');
    return notImplementedExitCode;
  }
}

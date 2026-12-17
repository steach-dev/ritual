import 'package:args/command_runner.dart';

import 'package:ritual/src/commands/agent_commands.dart';
import 'package:ritual/src/commands/doctor.dart';
import 'package:ritual/src/commands/hook.dart';
import 'package:ritual/src/commands/index_commands.dart';
import 'package:ritual/src/commands/init.dart';
import 'package:ritual/src/commands/run.dart';
import 'package:ritual/src/commands/task.dart';
import 'package:ritual/src/commands/verify.dart';

/// Builds the `ritual` command tree.
CommandRunner<int> buildCli() =>
    CommandRunner<int>('ritual', 'AI development harness for Dart and Flutter.')
      ..addCommand(DoctorCommand())
      ..addCommand(ContextCommand())
      ..addCommand(McpCommand())
      ..addCommand(InitCommand())
      ..addCommand(IndexCommand())
      ..addCommand(FindCommand())
      ..addCommand(TaskCommand())
      ..addCommand(VerifyCommand())
      ..addCommand(RunCommand())
      ..addCommand(HookCommand());

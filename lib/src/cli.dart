import 'package:args/command_runner.dart';

import 'package:ritual_cli/src/commands/agent_commands.dart';
import 'package:ritual_cli/src/commands/audit.dart';
import 'package:ritual_cli/src/commands/doctor.dart';
import 'package:ritual_cli/src/commands/hook.dart';
import 'package:ritual_cli/src/commands/index_commands.dart';
import 'package:ritual_cli/src/commands/init.dart';
import 'package:ritual_cli/src/commands/run.dart';
import 'package:ritual_cli/src/commands/setup.dart';
import 'package:ritual_cli/src/commands/task.dart';
import 'package:ritual_cli/src/commands/verify.dart';

/// Builds the `ritual` command tree.
CommandRunner<int> buildCli() =>
    CommandRunner<int>('ritual', 'AI development harness for Dart and Flutter.')
      ..addCommand(DoctorCommand())
      ..addCommand(ContextCommand())
      ..addCommand(McpCommand())
      ..addCommand(InitCommand())
      ..addCommand(SetupCommand())
      ..addCommand(IndexCommand())
      ..addCommand(FindCommand())
      ..addCommand(TaskCommand())
      ..addCommand(VerifyCommand())
      ..addCommand(AuditCommand())
      ..addCommand(RunCommand())
      ..addCommand(HookCommand());

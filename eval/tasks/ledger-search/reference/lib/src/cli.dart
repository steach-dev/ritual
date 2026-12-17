import 'package:args/command_runner.dart';

import 'cli_context.dart';
import 'commands/categories_command.dart';
import 'commands/list_command.dart';
import 'commands/record_command.dart';
import 'commands/remove_command.dart';
import 'commands/report_command.dart';
import 'commands/search_command.dart';

/// The `ledger` command runner, every command bound to [context].
CommandRunner<int> buildRunner(CliContext context) =>
    CommandRunner<int>('ledger', 'Track income and expenses.')
      ..addCommand(SpendCommand(context))
      ..addCommand(EarnCommand(context))
      ..addCommand(ListCommand(context))
      ..addCommand(ReportCommand(context))
      ..addCommand(RemoveCommand(context))
      ..addCommand(CategoriesCommand(context))
      ..addCommand(SearchCommand(context));

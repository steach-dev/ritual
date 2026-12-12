import 'package:args/command_runner.dart';

import '../cli_context.dart';
import '../parse/date.dart';

/// Base of every `ledger` command.
abstract class LedgerCommand extends Command<int> {
  LedgerCommand(this.context);

  final CliContext context;

  /// The value of [parse], or a usage error carrying its [FormatException] message.
  T parsed<T>(T Function() parse) {
    try {
      return parse();
    } on FormatException catch (error) {
      usageException(error.message);
    }
  }

  /// Option [name] parsed as a date, or null when it was not given.
  DateTime? dateOption(String name) {
    final text = argResults!.option(name);
    return text == null
        ? null
        : parsed(() => parseDate(text, today: context.today()));
  }
}

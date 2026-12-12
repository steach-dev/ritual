import '../format/date.dart';
import '../format/money.dart';
import '../parse/amount.dart';
import 'ledger_command.dart';

/// `spend` and `earn`: record an amount in a category.
abstract class RecordCommand extends LedgerCommand {
  RecordCommand(super.context) {
    argParser
      ..addOption(
        'date',
        abbr: 'd',
        help: 'yyyy-mm-dd, today or yesterday.',
        defaultsTo: 'today',
      )
      ..addOption('note', abbr: 'n', defaultsTo: '')
      ..addMultiOption('tag', abbr: 't');
  }

  /// 1 for income, -1 for an expense.
  int get sign;

  @override
  String get invocation => 'ledger $name <amount> <category>';

  @override
  int run() {
    final rest = argResults!.rest;
    if (rest.length != 2) usageException('Expected <amount> <category>.');
    final amount = parsed(() => parseAmount(rest[0]));
    if (amount <= 0) usageException('The amount must be positive.');
    final entry = context.ledger.add(
      date: dateOption('date')!,
      amountCents: sign * amount,
      category: rest[1].toLowerCase(),
      note: argResults!.option('note')!,
      tags: argResults!.multiOption('tag').toSet(),
    );
    context.out.writeln(
      'Added #${entry.id}: ${formatMoney(entry.amountCents, context.currency)} '
      '${entry.category} on ${formatDate(entry.date)}',
    );
    return 0;
  }
}

class SpendCommand extends RecordCommand {
  SpendCommand(super.context);

  @override
  String get name => 'spend';

  @override
  String get description => 'Record an expense.';

  @override
  int get sign => -1;
}

class EarnCommand extends RecordCommand {
  EarnCommand(super.context);

  @override
  String get name => 'earn';

  @override
  String get description => 'Record income.';

  @override
  int get sign => 1;
}

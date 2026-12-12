import '../format/money.dart';
import '../model/entry_filter.dart';
import 'ledger_command.dart';

/// `ledger total`: the sum of the matching entries.
class TotalCommand extends LedgerCommand {
  TotalCommand(super.context) {
    argParser
      ..addOption('category', help: 'Only this category.')
      ..addOption('from', help: 'First day, inclusive.')
      ..addOption('to', help: 'Last day, inclusive.');
  }

  @override
  String get name => 'total';

  @override
  String get description => 'Sum of the matching entries.';

  @override
  int run() {
    final entries = context.ledger.query(
      EntryFilter(
        category: argResults!.option('category')?.toLowerCase(),
        from: dateOption('from'),
        to: dateOption('to'),
      ),
    );
    final total = entries.fold(0, (sum, entry) => sum + entry.amountCents);
    context.out.writeln('Total: ${formatMoney(total, context.currency)}');
    return 0;
  }
}

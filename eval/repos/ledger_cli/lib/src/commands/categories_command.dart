import '../format/table.dart';
import 'ledger_command.dart';

/// `ledger categories`: every category with its number of entries.
class CategoriesCommand extends LedgerCommand {
  CategoriesCommand(super.context);

  @override
  String get name => 'categories';

  @override
  String get description => 'List categories and how many entries each has.';

  @override
  int run() {
    final counts = context.ledger.categoryCounts();
    context.out.writeln(
      counts.isEmpty
          ? 'No entries.'
          : renderTable(
              ['Category', 'Entries'],
              [
                for (final MapEntry(key: category, value: count)
                    in counts.entries)
                  [category, '$count'],
              ],
              rightAligned: {1},
            ),
    );
    return 0;
  }
}

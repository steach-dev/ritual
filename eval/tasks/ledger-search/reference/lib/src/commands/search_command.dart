import '../format/entry_table.dart';
import 'ledger_command.dart';

/// `ledger search <text>`: entries whose note or category contains the text, any case.
class SearchCommand extends LedgerCommand {
  SearchCommand(super.context);

  @override
  String get name => 'search';

  @override
  String get description => 'Entries whose note or category contains <text>.';

  @override
  String get invocation => 'ledger search <text>';

  @override
  int run() {
    final text = argResults!.rest.join(' ').trim().toLowerCase();
    if (text.isEmpty) usageException('Expected <text>.');
    final entries = [
      for (final entry in context.ledger.entries)
        if (entry.note.toLowerCase().contains(text) ||
            entry.category.contains(text))
          entry,
    ];
    context.out.writeln(
      entries.isEmpty ? 'No entries.' : entryTable(entries, context.currency),
    );
    return 0;
  }
}

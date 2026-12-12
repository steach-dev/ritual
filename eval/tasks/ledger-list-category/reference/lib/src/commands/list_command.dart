import '../format/entry_table.dart';
import '../model/entry_filter.dart';
import 'ledger_command.dart';

/// `ledger list`: entries, oldest first, optionally within dates or with a tag.
class ListCommand extends LedgerCommand {
  ListCommand(super.context) {
    argParser
      ..addOption('from', help: 'First day, inclusive.')
      ..addOption('to', help: 'Last day, inclusive.')
      ..addOption('tag', help: 'Only entries with this tag.')
      ..addOption('category', help: 'Only this category.');
  }

  @override
  String get name => 'list';

  @override
  String get description => 'Show entries, oldest first.';

  @override
  int run() {
    final entries = context.ledger.query(
      EntryFilter(
        from: dateOption('from'),
        to: dateOption('to'),
        tag: argResults!.option('tag'),
        category: argResults!.option('category')?.toLowerCase(),
      ),
    );
    context.out.writeln(
      entries.isEmpty ? 'No entries.' : entryTable(entries, context.currency),
    );
    return 0;
  }
}

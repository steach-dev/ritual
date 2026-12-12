import '../model/entry_filter.dart';
import '../report/category_report.dart';
import '../report/monthly_report.dart';
import 'ledger_command.dart';

/// How `ledger report` groups entries.
enum ReportKind { month, category }

/// `ledger report`: totals per month or per category.
class ReportCommand extends LedgerCommand {
  ReportCommand(super.context) {
    argParser
      ..addOption(
        'by',
        allowed: [for (final kind in ReportKind.values) kind.name],
        defaultsTo: ReportKind.month.name,
      )
      ..addOption('from', help: 'First day, inclusive.')
      ..addOption('to', help: 'Last day, inclusive.')
      ..addOption('category', help: 'Only this category.');
  }

  @override
  String get name => 'report';

  @override
  String get description => 'Totals per month or per category.';

  @override
  int run() {
    final entries = context.ledger.query(
      EntryFilter(
        from: dateOption('from'),
        to: dateOption('to'),
        category: argResults!.option('category')?.toLowerCase(),
      ),
    );
    final kind = ReportKind.values.byName(argResults!.option('by')!);
    context.out.writeln(
      entries.isEmpty
          ? 'No entries.'
          : switch (kind) {
              ReportKind.month => monthlyReport(entries, context.currency),
              ReportKind.category => categoryReport(entries, context.currency),
            },
    );
    return 0;
  }
}

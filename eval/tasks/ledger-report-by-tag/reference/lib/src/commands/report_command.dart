import '../model/entry_filter.dart';
import '../report/category_report.dart';
import '../report/monthly_report.dart';
import '../report/tag_report.dart';
import 'ledger_command.dart';

/// How `ledger report` groups entries.
enum ReportKind { month, category, tag }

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
      ..addOption('to', help: 'Last day, inclusive.');
  }

  @override
  String get name => 'report';

  @override
  String get description => 'Totals per month, category or tag.';

  @override
  int run() {
    final entries = context.ledger.query(
      EntryFilter(from: dateOption('from'), to: dateOption('to')),
    );
    final kind = ReportKind.values.byName(argResults!.option('by')!);
    context.out.writeln(
      entries.isEmpty
          ? 'No entries.'
          : switch (kind) {
              ReportKind.month => monthlyReport(entries, context.currency),
              ReportKind.category => categoryReport(entries, context.currency),
              ReportKind.tag => tagReport(entries, context.currency),
            },
    );
    return 0;
  }
}

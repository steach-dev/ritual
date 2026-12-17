import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final entries = [
    entry(1, '2026-02-03', -400, 'food'),
    entry(2, '2026-01-31', 1000, 'salary'),
    entry(3, '2026-01-05', -250, 'food'),
  ];

  test('totals per month, earliest first', () {
    final totals = monthlyTotals(entries);
    expect(totals.keys.map((month) => '$month'), ['2026-01', '2026-02']);
    expect(totals[const YearMonth(2026, 1)]!.net, 750);
  });

  test('table', () {
    expect(
      monthlyReport(entries, Currency.eur).split('\n')[2],
      '2026-01  €10.00    -€2.50   €7.50',
    );
  });
}

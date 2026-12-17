import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final entries = [
    entry(1, '2026-02-03', -300, 'food'),
    entry(2, '2026-01-31', 1000, 'salary'),
    entry(3, '2026-01-05', -100, 'travel'),
  ];

  test('expenses only, largest first, with shares', () {
    final rows = categoryBreakdown(entries);
    expect(rows.map((row) => row.category), ['food', 'travel']);
    expect(rows.first.share, 0.75);
  });

  test('table', () {
    expect(
      categoryReport(entries, Currency.eur).split('\n')[2],
      'food      -€3.00  75.0%',
    );
  });
}

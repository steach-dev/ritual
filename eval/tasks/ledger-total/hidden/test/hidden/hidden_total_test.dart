import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final entries = [
    entry(1, '2026-01-05', -100000, 'groceries'),
    entry(2, '2026-01-20', -23450, 'groceries'),
    entry(3, '2026-02-01', 5000, 'salary'),
  ];

  test('sums everything', () async {
    final harness = Harness(entries: entries);
    await harness.run(['total']);
    expect(harness.lines.single, 'Total: -€1,184.50');
  });

  test('one category, any case', () async {
    final harness = Harness(entries: entries);
    await harness.run(['total', '--category', 'Groceries']);
    expect(harness.lines.single, 'Total: -€1,234.50');
  });

  test('from narrows', () async {
    final harness = Harness(entries: entries);
    await harness.run(['total', '--from', '2026-01-10']);
    expect(harness.lines.single, 'Total: -€184.50');
  });

  test('ledger currency', () async {
    final harness = Harness(entries: entries, currency: Currency.usd);
    await harness.run(['total', '--category', 'salary']);
    expect(harness.lines.single, r'Total: $50.00');
  });
}

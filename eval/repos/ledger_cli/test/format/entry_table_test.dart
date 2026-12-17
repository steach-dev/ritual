import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('one row per entry with formatted amounts', () {
    final table = entryTable([
      entry(1, '2026-01-05', -1250, 'food', note: 'Market'),
    ], Currency.eur);
    expect(table.split('\n').last, contains('2026-01-05  -€12.50  food'));
  });
}

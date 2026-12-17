import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('one decimal digit is tenths', () {
    expect(parseAmount('12.5'), 1250);
    expect(parseAmount('-0.5'), -50);
  });

  test('two digits are unchanged', () {
    expect(parseAmount('12.05'), 1205);
  });

  test('spend 12.5 records 12.50', () async {
    final harness = Harness();
    await harness.run(['spend', '12.5', 'food']);
    expect(harness.store.entries.single.amountCents, -1250);
  });
}

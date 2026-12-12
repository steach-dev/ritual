import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('symbol, separators and two decimals', () {
    expect(formatMoney(123450, Currency.eur), '€1,234.50');
    expect(formatMoney(5, Currency.usd), r'$0.05');
  });

  test('expenses carry a leading minus', () {
    expect(formatMoney(-120000000, Currency.gbp), '-£1,200,000.00');
  });

  test('groupThousands', () {
    expect(groupThousands(0), '0');
    expect(groupThousands(999), '999');
    expect(groupThousands(1000), '1,000');
  });
}

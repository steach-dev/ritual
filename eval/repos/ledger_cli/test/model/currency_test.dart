import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('parses codes in any case', () {
    expect(Currency.parse(' USD '), Currency.usd);
  });

  test('rejects unknown codes', () {
    expect(() => Currency.parse('btc'), throwsFormatException);
  });
}

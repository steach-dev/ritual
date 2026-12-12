import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('one decimal digit is tenths', () {
    expect(parseAmount('12.5'), 1250);
  });
}

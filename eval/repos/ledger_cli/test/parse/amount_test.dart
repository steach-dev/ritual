import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('whole and two-decimal amounts', () {
    expect(parseAmount('3'), 300);
    expect(parseAmount('12.50'), 1250);
    expect(parseAmount('-4.25'), -425);
  });

  test('thousands separators are ignored', () {
    expect(parseAmount('1,234.56'), 123456);
  });

  test('rejects text', () {
    expect(() => parseAmount('ten'), throwsFormatException);
    expect(() => parseAmount('1.234'), throwsFormatException);
  });
}

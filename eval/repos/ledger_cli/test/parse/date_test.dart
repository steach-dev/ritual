import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  final today = DateTime(2026, 3, 1, 18);

  test('iso days', () {
    expect(parseDate('2026-02-28', today: today), DateTime(2026, 2, 28));
  });

  test('today and yesterday', () {
    expect(parseDate('today', today: today), DateTime(2026, 3, 1));
    expect(parseDate('Yesterday', today: today), DateTime(2026, 2, 28));
  });

  test('impossible dates', () {
    expect(() => parseDate('2026-02-30', today: today), throwsFormatException);
    expect(() => parseDate('03/01/2026', today: today), throwsFormatException);
  });
}

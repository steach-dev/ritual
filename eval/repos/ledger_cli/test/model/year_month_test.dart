import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('orders by year, then month', () {
    final months = [
      const YearMonth(2026, 1),
      const YearMonth(2025, 12),
      const YearMonth(2025, 2),
    ]..sort();
    expect(months.map((month) => '$month'), ['2025-02', '2025-12', '2026-01']);
  });

  test('contains', () {
    expect(const YearMonth(2026, 2).contains(DateTime(2026, 2, 28)), isTrue);
    expect(const YearMonth(2026, 2).contains(DateTime(2025, 2, 28)), isFalse);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/core/date/day.dart';

void main() {
  test('dayOf drops the time', () {
    expect(dayOf(DateTime(2026, 3, 15, 23, 59)), DateTime(2026, 3, 15));
  });

  test('addDays crosses month ends', () {
    expect(addDays(DateTime(2026, 2, 28), 1), DateTime(2026, 3, 1));
  });

  test('weeks start on Monday', () {
    expect(startOfWeek(DateTime(2026, 3, 11)), DateTime(2026, 3, 9));
    expect(startOfWeek(DateTime(2026, 3, 9)), DateTime(2026, 3, 9));
  });

  test('weekOf lists Monday to Sunday', () {
    final week = weekOf(DateTime(2026, 3, 12));
    expect(
      [week.first, week.last],
      [DateTime(2026, 3, 9), DateTime(2026, 3, 15)],
    );
  });
}

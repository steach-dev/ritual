import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/streak.dart';

void main() {
  final today = DateTime(2026, 3, 15, 20);

  test('counts back from today', () {
    final days = {
      DateTime(2026, 3, 13),
      DateTime(2026, 3, 14),
      DateTime(2026, 3, 15),
    };
    expect(currentStreak(days, today), 3);
  });

  test('a gap ends the streak', () {
    final days = {
      DateTime(2026, 3, 12),
      DateTime(2026, 3, 14),
      DateTime(2026, 3, 15),
    };
    expect(currentStreak(days, today), 2);
  });

  test('nothing done', () {
    expect(currentStreak({}, today), 0);
  });

  test('longest run across a month end', () {
    final days = {
      DateTime(2026, 2, 27), DateTime(2026, 2, 28), DateTime(2026, 3, 1), //
      DateTime(2026, 3, 10), DateTime(2026, 3, 11),
    };
    expect(longestStreak(days), 3);
  });
}

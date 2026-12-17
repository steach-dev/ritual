import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/streak.dart';

void main() {
  test('ends yesterday', () {
    expect(currentStreak({DateTime(2026, 3, 14)}, DateTime(2026, 3, 15)), 1);
  });
}

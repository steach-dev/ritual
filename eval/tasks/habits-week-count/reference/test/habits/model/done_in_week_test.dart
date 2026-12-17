import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';

void main() {
  test('counts the Monday-Sunday week', () {
    final habit = Habit(
      id: 'h1',
      name: 'Run',
      completions: {DateTime(2026, 3, 8), DateTime(2026, 3, 9)},
    );
    expect(habit.doneInWeek(DateTime(2026, 3, 15)), 1);
  });
}

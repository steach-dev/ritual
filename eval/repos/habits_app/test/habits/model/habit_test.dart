import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';

void main() {
  const habit = Habit(id: 'h1', name: 'Read');

  test('toggled ticks a day, ignoring the time', () {
    final ticked = habit.toggled(DateTime(2026, 3, 15, 18));
    expect(ticked.isDoneOn(DateTime(2026, 3, 15)), isTrue);
  });

  test('toggling twice unticks', () {
    final day = DateTime(2026, 3, 15);
    expect(habit.toggled(day).toggled(day).completions, isEmpty);
  });
}

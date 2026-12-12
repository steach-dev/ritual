import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_habits.dart';

void main() {
  // Today (testToday) is Sunday 15 March; that week is 9-15 March.
  final habit = Habit(
    id: 'h1',
    name: 'Run',
    weeklyTarget: 5,
    completions: {march(8), march(9), march(11), march(15)},
  );

  test('a Sunday belongs to the week that started on Monday', () {
    expect(habit.doneInWeek(march(15)), 3);
  });

  test('Monday starts a week', () {
    expect(habit.doneInWeek(march(9)), 3);
    expect(habit.doneInWeek(march(8)), 1);
  });

  testWidgets('the tile shows done/target', (tester) async {
    await pumpHabits(tester, [habit]);
    expect(find.textContaining('3/5 this week'), findsOneWidget);
  });
}

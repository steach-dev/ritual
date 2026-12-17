import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_habits.dart';

import 'package:habits_app/habits/view/habit_tile.dart';
import 'package:habits_app/habits/view/week_strip.dart';

void main() {
  const habits = [
    Habit(
      id: 'h1',
      name: 'Practise the cello for thirty minutes every single day',
    ),
    Habit(id: 'h2', name: 'Run'),
  ];

  testWidgets('every tile has a week strip', (tester) async {
    await pumpHabits(tester, habits, width: 320);
    expect(
      find.descendant(
        of: find.byType(HabitTile),
        matching: find.byType(WeekStrip),
      ),
      findsNWidgets(2),
    );
  });

  testWidgets('no overflow at 320 px', (tester) async {
    await pumpHabits(tester, habits, width: 320);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping Monday in a tile ticks it', (tester) async {
    final cubit = await pumpHabits(tester, habits, width: 320);
    final monday = find
        .descendant(of: find.byType(WeekStrip), matching: find.text('M'))
        .last;
    await tester.tap(monday);
    await tester.pump();
    expect(cubit.state.habit('h2')!.isDoneOn(march(9)), isTrue);
  });
}

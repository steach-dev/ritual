import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_habits.dart';

void main() {
  final habits = [
    const Habit(id: 'h1', name: 'Read'),
    Habit(id: 'h2', name: 'Run', completions: {march(14)}),
    const Habit(id: 'h3', name: 'Stretch'),
  ];

  test('undoRemove restores position and completions', () async {
    final cubit = await loadedCubit(habits);
    await cubit.remove('h2');
    await cubit.undoRemove();
    expect(cubit.state.habits.map((habit) => habit.id), ['h1', 'h2', 'h3']);
    expect(cubit.state.habit('h2')!.isDoneOn(march(14)), isTrue);
  });

  testWidgets('swipe deletes and offers undo', (tester) async {
    final cubit = await pumpHabits(tester, habits);
    await tester.drag(find.text('Run'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    expect(cubit.state.habit('h2'), isNull);
    expect(find.text('Deleted Run'), findsOneWidget);
  });

  testWidgets('Undo brings it back', (tester) async {
    final cubit = await pumpHabits(tester, habits);
    await tester.drag(find.text('Run'), const Offset(-500, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(cubit.state.habits.map((habit) => habit.id), ['h1', 'h2', 'h3']);
  });
}

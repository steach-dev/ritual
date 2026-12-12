import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_habits.dart';

void main() {
  testWidgets('lists habits with their streak', (tester) async {
    await pumpHabits(tester, [
      Habit(id: 'h1', name: 'Read', completions: {march(14), march(15)}),
      const Habit(id: 'h2', name: 'Run'),
    ]);
    expect(find.text('2 days streak'), findsOneWidget);
    expect(find.text('No streak'), findsOneWidget);
  });

  testWidgets('empty list', (tester) async {
    await pumpHabits(tester, []);
    expect(find.textContaining('No habits yet'), findsOneWidget);
  });

  testWidgets('the checkbox ticks today', (tester) async {
    final cubit = await pumpHabits(tester, [
      const Habit(id: 'h1', name: 'Read'),
    ]);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    expect(cubit.state.habit('h1')!.isDoneOn(testToday), isTrue);
  });

  testWidgets('+ adds a habit', (tester) async {
    final cubit = await pumpHabits(tester, []);
    await tester.tap(find.byTooltip('Add habit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Stretch');
    await tester.tap(find.text('Add'));
    await tester.pumpAndSettle();
    expect(cubit.state.habits.single.name, 'Stretch');
  });

  testWidgets('tapping a habit opens it', (tester) async {
    await pumpHabits(tester, [const Habit(id: 'h1', name: 'Read')]);
    await tester.tap(find.text('Read'));
    await tester.pumpAndSettle();
    expect(find.text('Longest streak: 0 days'), findsOneWidget);
  });

  testWidgets('fits a 320 px phone', (tester) async {
    await pumpHabits(tester, [
      const Habit(
        id: 'h1',
        name: 'Practise the cello for thirty minutes every day',
      ),
    ], width: 320);
    expect(tester.takeException(), isNull);
  });
}

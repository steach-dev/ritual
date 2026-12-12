import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../support/pump_habits.dart';

import 'package:habits_app/habits/model/streak.dart';

void main() {
  final done = {march(12), march(13), march(14)};

  test('a run ending yesterday still counts', () {
    expect(currentStreak(done, march(15)), 3);
    expect(currentStreak({...done, march(15)}, march(15)), 4);
  });

  test('two days ago breaks it', () {
    expect(currentStreak(done, march(16)), 0);
  });

  testWidgets('the tile shows it in the morning', (tester) async {
    await pumpHabits(tester, [
      Habit(id: 'h1', name: 'Read', completions: done),
    ]);
    expect(find.text('3 days streak'), findsOneWidget);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_habits.dart';

import 'package:habits_app/habits/view/week_strip.dart';

void main() {
  testWidgets('tile shows the week', (tester) async {
    await pumpHabits(tester, [const Habit(id: 'h1', name: 'Read')], width: 320);
    expect(find.byType(WeekStrip), findsOneWidget);
  });
}

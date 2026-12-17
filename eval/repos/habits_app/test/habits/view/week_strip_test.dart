import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:habits_app/habits/view/week_strip.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_habits.dart';

void main() {
  testWidgets('seven days, Monday first, fixed width', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WeekStrip(
            habit: const Habit(id: 'h1', name: 'Read'),
            today: testToday,
          ),
        ),
      ),
    );
    final labels = tester
        .widgetList<Text>(find.byType(Text))
        .map((text) => text.data);
    expect(labels, ['M', 'T', 'W', 'T', 'F', 'S', 'S']);
    expect(
      tester.getSize(find.byType(WeekStrip)).width,
      7 * WeekStrip.dayExtent,
    );
  });
}

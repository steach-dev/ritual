import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/cubit/habits_cubit.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:habits_app/habits/view/habit_detail_page.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/pump_habits.dart';

void main() {
  late HabitsCubit cubit;

  Future<void> pumpDetail(WidgetTester tester) async {
    cubit = await loadedCubit([
      Habit(
        id: 'h1',
        name: 'Read',
        completions: {march(9), march(10), march(11)},
      ),
    ]);
    await tester.pumpWidget(
      MaterialApp(
        home: BlocProvider.value(
          value: cubit,
          child: const HabitDetailPage(id: 'h1'),
        ),
      ),
    );
  }

  testWidgets('shows both streaks', (tester) async {
    await pumpDetail(tester);
    expect(find.text('Current streak: 0 days'), findsOneWidget);
    expect(find.text('Longest streak: 3 days'), findsOneWidget);
  });

  testWidgets('tapping a day in the week toggles it', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.text('F'));
    await tester.pump();
    expect(cubit.state.habit('h1')!.isDoneOn(march(13)), isTrue);
  });

  testWidgets('rename', (tester) async {
    await pumpDetail(tester);
    await tester.tap(find.byTooltip('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Read fiction');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Read fiction'), findsOneWidget);
  });
}

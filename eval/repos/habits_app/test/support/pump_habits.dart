import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:habits_app/habits/cubit/habits_cubit.dart';
import 'package:habits_app/habits/data/habit_repository.dart';
import 'package:habits_app/habits/model/habit.dart';
import 'package:habits_app/habits/view/habits_page.dart';
import 'package:material_ui/material_ui.dart';

/// "Today" in widget tests: Sunday 15 March 2026.
final testToday = DateTime(2026, 3, 15, 10);

/// A loaded cubit over [habits] whose clock reads [today].
Future<HabitsCubit> loadedCubit(List<Habit> habits, {DateTime? today}) async {
  final cubit = HabitsCubit(
    InMemoryHabitRepository(habits),
    clock: () => today ?? testToday,
  );
  await cubit.load();
  return cubit;
}

/// Pumps [HabitsPage] over [habits] on a phone [width] px wide; returns its cubit.
Future<HabitsCubit> pumpHabits(
  WidgetTester tester,
  List<Habit> habits, {
  DateTime? today,
  double width = 400,
}) async {
  tester.view.physicalSize = Size(width, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final cubit = await loadedCubit(habits, today: today);
  await tester.pumpWidget(
    MaterialApp(
      home: BlocProvider.value(value: cubit, child: const HabitsPage()),
    ),
  );
  return cubit;
}

/// A calendar day in March 2026.
DateTime march(int day) => DateTime(2026, 3, day);

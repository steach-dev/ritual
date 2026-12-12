import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/format/plural.dart';
import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../model/streak.dart';
import 'rename_habit_dialog.dart';
import 'week_strip.dart';

/// Opens the detail page of habit [id], sharing the current [HabitsCubit].
void openHabit(BuildContext context, String id) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => BlocProvider.value(
      value: context.read<HabitsCubit>(),
      child: HabitDetailPage(id: id),
    ),
  ),
);

/// One habit: streaks, this week (tap a day to tick it) and renaming.
class HabitDetailPage extends StatelessWidget {
  const HabitDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context) => BlocBuilder<HabitsCubit, HabitsState>(
    builder: (context, state) {
      final habit = state.habit(id);
      if (habit == null) {
        return Scaffold(
          appBar: AppBar(),
          body: const Center(child: Text('Habit not found.')),
        );
      }
      final cubit = context.read<HabitsCubit>();
      return Scaffold(
        appBar: AppBar(
          title: Text(habit.name),
          actions: [
            IconButton(
              tooltip: 'Rename',
              icon: const Icon(Icons.edit),
              onPressed: () => renameHabit(context, habit),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Current streak: ${plural(currentStreak(habit.completions, cubit.today), 'day')}',
              ),
              Text(
                'Longest streak: ${plural(longestStreak(habit.completions), 'day')}',
              ),
              const SizedBox(height: 16),
              WeekStrip(
                habit: habit,
                today: cubit.today,
                onToggle: (day) => cubit.toggle(habit.id, day),
              ),
            ],
          ),
        ),
      );
    },
  );
}

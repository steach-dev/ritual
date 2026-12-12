import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import 'add_habit_dialog.dart';
import 'habit_detail_page.dart';
import 'habit_tile.dart';

class HabitsPage extends StatelessWidget {
  const HabitsPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Habits')),
    body: BlocBuilder<HabitsCubit, HabitsState>(
      builder: (context, state) => switch (state.status) {
        HabitsStatus.loading => const Center(
          child: CircularProgressIndicator(),
        ),
        HabitsStatus.failure => const Center(
          child: Text('Could not load habits.'),
        ),
        HabitsStatus.ready when state.habits.isEmpty => const Center(
          child: Text('No habits yet. Add one with +.'),
        ),
        HabitsStatus.ready => ListView(
          children: [
            for (final habit in state.habits)
              HabitTile(
                habit: habit,
                today: context.read<HabitsCubit>().today,
                onToggleToday: () =>
                    context.read<HabitsCubit>().toggleToday(habit.id),
                onToggle: (day) =>
                    context.read<HabitsCubit>().toggle(habit.id, day),
                onOpen: () => openHabit(context, habit.id),
              ),
          ],
        ),
      },
    ),
    floatingActionButton: FloatingActionButton(
      tooltip: 'Add habit',
      onPressed: () => addHabit(context),
      child: const Icon(Icons.add),
    ),
  );
}

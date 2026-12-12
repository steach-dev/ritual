import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/habits_cubit.dart';
import '../cubit/habits_state.dart';
import '../model/habit.dart';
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
              Dismissible(
                key: ValueKey(habit.id),
                background: const ColoredBox(color: Colors.red),
                onDismissed: (_) => _deleted(context, habit),
                child: HabitTile(
                  habit: habit,
                  today: context.read<HabitsCubit>().today,
                  onToggleToday: () =>
                      context.read<HabitsCubit>().toggleToday(habit.id),
                  onOpen: () => openHabit(context, habit.id),
                ),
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

void _deleted(BuildContext context, Habit habit) {
  final cubit = context.read<HabitsCubit>()..remove(habit.id);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text('Deleted ${habit.name}'),
        action: SnackBarAction(label: 'Undo', onPressed: cubit.undoRemove),
      ),
    );
}

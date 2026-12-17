import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/habits_cubit.dart';
import '../model/habit.dart';
import 'name_dialog.dart';

/// Asks for a new name for [habit] and renames it.
Future<void> renameHabit(BuildContext context, Habit habit) async {
  final cubit = context.read<HabitsCubit>();
  final name = await askForName(
    context,
    title: 'Rename habit',
    action: 'Save',
    initial: habit.name,
  );
  if (name != null) await cubit.rename(habit.id, name);
}

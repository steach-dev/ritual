import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../cubit/habits_cubit.dart';
import 'name_dialog.dart';

/// Asks for a name and adds the habit.
Future<void> addHabit(BuildContext context) async {
  final cubit = context.read<HabitsCubit>();
  final name = await askForName(context, title: 'New habit', action: 'Add');
  if (name != null) await cubit.add(name);
}

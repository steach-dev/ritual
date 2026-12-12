import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'habits/cubit/habits_cubit.dart';
import 'habits/data/habit_repository.dart';
import 'habits/view/habits_page.dart';

class App extends StatelessWidget {
  const App({super.key, required this.repository});

  final HabitRepository repository;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Habits',
    theme: appTheme,
    home: BlocProvider(
      create: (_) => HabitsCubit(repository)..load(),
      child: const HabitsPage(),
    ),
  );
}

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'habits/data/habit_repository.dart';

void main() => runApp(App(repository: InMemoryHabitRepository.sample()));

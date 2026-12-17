import '../../core/date/day.dart';
import '../../core/theme/habit_color.dart';
import '../model/habit.dart';

/// Where habits are kept.
abstract interface class HabitRepository {
  Future<List<Habit>> load();

  Future<void> save(List<Habit> habits);
}

/// Habits in memory.
class InMemoryHabitRepository implements HabitRepository {
  InMemoryHabitRepository([List<Habit> habits = const []]) : _habits = habits;

  /// A few habits to start with, done on some recent days.
  factory InMemoryHabitRepository.sample() {
    final today = dayOf(DateTime.now());
    return InMemoryHabitRepository([
      Habit(
        id: 'h1',
        name: 'Read',
        completions: {
          for (var days = 1; days <= 4; days++) addDays(today, -days),
        },
      ),
      Habit(
        id: 'h2',
        name: 'Run',
        color: HabitColor.orange,
        weeklyTarget: 3,
        completions: {addDays(today, -2)},
      ),
    ]);
  }

  List<Habit> _habits;

  @override
  Future<List<Habit>> load() async => [..._habits];

  @override
  Future<void> save(List<Habit> habits) async => _habits = [...habits];
}

import '../model/habit.dart';

enum HabitsStatus { loading, ready, failure }

class HabitsState {
  const HabitsState({
    this.status = HabitsStatus.loading,
    this.habits = const [],
  });

  final HabitsStatus status;
  final List<Habit> habits;

  Habit? habit(String id) {
    for (final habit in habits) {
      if (habit.id == id) return habit;
    }
    return null;
  }

  HabitsState copyWith({HabitsStatus? status, List<Habit>? habits}) =>
      HabitsState(status: status ?? this.status, habits: habits ?? this.habits);
}

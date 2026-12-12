import '../../core/date/day.dart';
import '../../core/theme/habit_color.dart';

/// A habit and the calendar days it was done.
class Habit {
  const Habit({
    required this.id,
    required this.name,
    this.color = HabitColor.teal,
    this.weeklyTarget = 7,
    this.completions = const {},
  });

  final String id;
  final String name;
  final HabitColor color;

  /// How many days a week the habit should be done (1-7).
  final int weeklyTarget;

  /// Days done, each at local midnight.
  final Set<DateTime> completions;

  bool isDoneOn(DateTime day) => completions.contains(dayOf(day));

  /// Days done in the Monday-to-Sunday week containing [day].
  int doneInWeek(DateTime day) => weekOf(day).where(isDoneOn).length;

  /// This habit with [day] ticked if it was not, unticked if it was.
  Habit toggled(DateTime day) {
    final date = dayOf(day);
    return copyWith(
      completions: completions.contains(date)
          ? (completions.toSet()..remove(date))
          : {...completions, date},
    );
  }

  Habit copyWith({
    String? name,
    HabitColor? color,
    int? weeklyTarget,
    Set<DateTime>? completions,
  }) => Habit(
    id: id,
    name: name ?? this.name,
    color: color ?? this.color,
    weeklyTarget: weeklyTarget ?? this.weeklyTarget,
    completions: completions ?? this.completions,
  );
}

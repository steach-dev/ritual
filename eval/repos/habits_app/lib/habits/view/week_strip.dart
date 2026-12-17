import 'package:material_ui/material_ui.dart';

import '../../core/date/day.dart';
import '../../core/date/weekday_label.dart';
import '../model/habit.dart';

/// The seven days of this week (Monday first) as dots; filled when the habit was done.
class WeekStrip extends StatelessWidget {
  const WeekStrip({
    super.key,
    required this.habit,
    required this.today,
    this.onToggle,
  });

  /// Width of one day dot, spacing included.
  static const dayExtent = 32.0;

  final Habit habit;
  final DateTime today;

  /// Called with the day tapped; null makes the strip read-only.
  final ValueChanged<DateTime>? onToggle;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final day in weekOf(today))
        _DayDot(
          label: weekdayInitial(day),
          done: habit.isDoneOn(day),
          isToday: day == dayOf(today),
          color: habit.color.color,
          onTap: onToggle == null ? null : () => onToggle!(day),
        ),
    ],
  );
}

class _DayDot extends StatelessWidget {
  const _DayDot({
    required this.label,
    required this.done,
    required this.isToday,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool done;
  final bool isToday;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: WeekStrip.dayExtent,
    child: Padding(
      padding: const EdgeInsets.all(2),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? color : null,
            border: Border.all(color: color, width: isToday ? 2 : 1),
          ),
          child: Center(
            child: Text(
              label,
              style: TextStyle(
                color: done ? Colors.white : color,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

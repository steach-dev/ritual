import 'package:material_ui/material_ui.dart';

import '../../core/format/plural.dart';
import '../model/habit.dart';
import '../model/streak.dart';

/// One row of the habit list: colour, name, streak and today's checkbox.
class HabitTile extends StatelessWidget {
  const HabitTile({
    super.key,
    required this.habit,
    required this.today,
    required this.onToggleToday,
    required this.onOpen,
  });

  final Habit habit;
  final DateTime today;
  final VoidCallback onToggleToday;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final streak = currentStreak(habit.completions, today);
    return InkWell(
      onTap: onOpen,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: habit.color.color,
              child: Text(habit.name.characters.first.toUpperCase()),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    habit.name,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    streak == 0
                        ? 'No streak'
                        : '${plural(streak, 'day')} streak',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    '${habit.doneInWeek(today)}/${habit.weeklyTarget} this week',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Checkbox(
              value: habit.isDoneOn(today),
              onChanged: (_) => onToggleToday(),
            ),
          ],
        ),
      ),
    );
  }
}

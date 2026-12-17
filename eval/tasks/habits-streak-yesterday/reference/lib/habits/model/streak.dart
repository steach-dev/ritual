import '../../core/date/day.dart';

/// Consecutive days done, ending today. A habit not yet ticked today keeps its streak
/// until the day is over, so the run may also end yesterday.
int currentStreak(Set<DateTime> completions, DateTime today) {
  var day = dayOf(today);
  if (!completions.contains(day)) day = addDays(day, -1);
  var streak = 0;
  while (completions.contains(day)) {
    streak++;
    day = addDays(day, -1);
  }
  return streak;
}

/// The longest run of consecutive days in [completions].
int longestStreak(Set<DateTime> completions) {
  var longest = 0;
  for (final day in completions) {
    if (completions.contains(addDays(day, -1))) continue;
    var length = 1;
    while (completions.contains(addDays(day, length))) {
      length++;
    }
    if (length > longest) longest = length;
  }
  return longest;
}

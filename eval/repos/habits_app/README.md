# habits_app

Track daily habits. Each habit has a colour, a weekly target and the days it was done.

- `lib/core` - dates (weeks start on Monday), formatting, theme.
- `lib/habits/model` - `Habit`, streaks.
- `lib/habits/data` - the repository (in memory for now).
- `lib/habits/cubit` - `HabitsCubit` owns the list; widgets never change habits directly.
- `lib/habits/view` - pages and widgets.

Widgets must lay out on a 320 px wide phone.

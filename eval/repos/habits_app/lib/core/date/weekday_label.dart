const _initials = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

/// One-letter weekday label: `M` for Monday ... `S` for Sunday.
String weekdayInitial(DateTime day) => _initials[day.weekday - 1];

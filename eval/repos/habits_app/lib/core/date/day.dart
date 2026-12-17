/// [moment] at local midnight: the calendar day it falls on.
DateTime dayOf(DateTime moment) =>
    DateTime(moment.year, moment.month, moment.day);

/// [day] moved by [days] calendar days (safe across daylight-saving changes).
DateTime addDays(DateTime day, int days) =>
    DateTime(day.year, day.month, day.day + days);

/// The Monday that starts the week containing [day]. Weeks run Monday to Sunday.
DateTime startOfWeek(DateTime day) =>
    addDays(dayOf(day), -(day.weekday - DateTime.monday));

/// The seven days, Monday first, of the week containing [day].
List<DateTime> weekOf(DateTime day) {
  final monday = startOfWeek(day);
  return [for (var offset = 0; offset < 7; offset++) addDays(monday, offset)];
}

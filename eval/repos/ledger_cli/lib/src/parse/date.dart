final _isoDay = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

/// Parses `yyyy-mm-dd`, `today` or `yesterday` into a calendar day relative to [today].
DateTime parseDate(String text, {required DateTime today}) {
  final trimmed = text.trim().toLowerCase();
  if (trimmed == 'today') return DateTime(today.year, today.month, today.day);
  if (trimmed == 'yesterday') {
    return DateTime(today.year, today.month, today.day - 1);
  }
  final match = _isoDay.firstMatch(trimmed);
  if (match == null) throw FormatException('Not a date (yyyy-mm-dd): $text');
  final year = int.parse(match.group(1)!);
  final month = int.parse(match.group(2)!);
  final day = int.parse(match.group(3)!);
  final date = DateTime(year, month, day);
  if (date.month != month || date.day != day) {
    throw FormatException('No such date: $text');
  }
  return date;
}

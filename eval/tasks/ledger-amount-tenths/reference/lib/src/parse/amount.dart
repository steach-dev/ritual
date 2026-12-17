final _amount = RegExp(r'^([+-]?)(\d+)(?:\.(\d{1,2}))?$');

/// Parses a decimal amount such as `12.50`, `-3` or `1,234.5` into cents.
/// Thousands separators are ignored. Throws [FormatException] for anything else.
int parseAmount(String text) {
  final match = _amount.firstMatch(text.trim().replaceAll(',', ''));
  if (match == null) throw FormatException('Not an amount: $text');
  final whole = int.parse(match.group(2)!);
  final fraction = int.parse((match.group(3) ?? '').padRight(2, '0'));
  final cents = whole * 100 + fraction;
  return match.group(1) == '-' ? -cents : cents;
}

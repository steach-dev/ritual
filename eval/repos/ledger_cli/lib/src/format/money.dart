import '../model/currency.dart';

/// [cents] as `€1,234.50`: currency symbol, thousands separators, two decimals, leading minus.
String formatMoney(int cents, Currency currency) {
  final sign = cents < 0 ? '-' : '';
  final absolute = cents.abs();
  final whole = groupThousands(absolute ~/ 100);
  final fraction = (absolute % 100).toString().padLeft(2, '0');
  return '$sign${currency.symbol}$whole.$fraction';
}

/// [value] (not negative) with a comma every three digits: `1234567` -> `1,234,567`.
String groupThousands(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) buffer.write(',');
    buffer.write(digits[index]);
  }
  return buffer.toString();
}

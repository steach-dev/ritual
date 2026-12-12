/// [quantity] without trailing zeros: `2`, `1.5`, `0.25`.
String formatQuantity(double quantity) {
  if (quantity == quantity.roundToDouble()) return '${quantity.round()}';
  return quantity
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// A cooking time: `45 min`, `1 h 15 min`, `2 h`.
String formatMinutes(int minutes) {
  final hours = minutes ~/ 60;
  final rest = minutes % 60;
  if (hours == 0) return '$rest min';
  return rest == 0 ? '$hours h' : '$hours h $rest min';
}

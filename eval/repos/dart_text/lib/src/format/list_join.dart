/// Joins [items] for prose: `a`, `a and b`, `a, b and c`; [oxfordComma] adds the final comma.
String joinList(
  List<String> items, {
  String conjunction = 'and',
  bool oxfordComma = false,
}) {
  if (items.isEmpty) return '';
  if (items.length == 1) return items.single;
  final head = items.sublist(0, items.length - 1).join(', ');
  final comma = oxfordComma && items.length > 2 ? ',' : '';
  return '$head$comma $conjunction ${items.last}';
}

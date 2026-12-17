/// How often each character of [text] occurs, ignoring whitespace.
Map<String, int> charFrequency(String text) {
  final counts = <String, int>{};
  for (final rune in text.runes) {
    final char = String.fromCharCode(rune);
    if (char.trim().isEmpty) continue;
    counts.update(char, (count) => count + 1, ifAbsent: () => 1);
  }
  return counts;
}

import '../tokenize/words.dart';

/// The number of words in [text].
int wordCount(String text) => words(text).length;

/// How often each lowercase word occurs in [text], most frequent first.
List<MapEntry<String, int>> wordFrequency(String text) {
  final counts = <String, int>{};
  for (final word in words(text)) {
    counts.update(word.toLowerCase(), (count) => count + 1, ifAbsent: () => 1);
  }
  return counts.entries.toList()
    ..sort((left, right) => right.value.compareTo(left.value));
}

import 'word_count.dart';

/// Minutes needed to read [text] at [wordsPerMinute], rounded up, at least one.
int readingMinutes(String text, {int wordsPerMinute = 200}) {
  final minutes = (wordCount(text) / wordsPerMinute).ceil();
  return minutes < 1 ? 1 : minutes;
}

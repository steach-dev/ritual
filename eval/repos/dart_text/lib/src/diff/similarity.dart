import 'dart:math';

import 'levenshtein.dart';

/// 1.0 for equal strings down to 0.0, from the edit distance over the longer length.
double similarity(String left, String right) {
  final longest = max(left.length, right.length);
  if (longest == 0) return 1;
  return 1 - levenshtein(left, right) / longest;
}

/// The candidate closest to [query], or null when none reaches [threshold].
String? closest(
  String query,
  Iterable<String> candidates, {
  double threshold = 0.5,
}) {
  String? best;
  var bestScore = threshold;
  for (final candidate in candidates) {
    final score = similarity(query.toLowerCase(), candidate.toLowerCase());
    if (score >= bestScore) {
      best = candidate;
      bestScore = score;
    }
  }
  return best;
}

import 'dart:math';

/// Edits (insert, delete, substitute) needed to turn [source] into [target].
int levenshtein(String source, String target) {
  if (source == target) return 0;
  if (source.isEmpty) return target.length;
  if (target.isEmpty) return source.length;
  var previous = List<int>.generate(target.length + 1, (index) => index);
  for (var row = 1; row <= source.length; row++) {
    final current = [row, ...List<int>.filled(target.length, 0)];
    for (var column = 1; column <= target.length; column++) {
      final cost = source[row - 1] == target[column - 1] ? 0 : 1;
      current[column] = min(
        min(current[column - 1] + 1, previous[column] + 1),
        previous[column - 1] + cost,
      );
    }
    previous = current;
  }
  return previous[target.length];
}

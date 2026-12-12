import '../tokenize/words.dart';

/// `user_id value` → `userIdValue`.
String camelCase(String text) {
  final parts = identifierWords(text);
  if (parts.isEmpty) return '';
  return parts.first + parts.skip(1).map(capitalize).join();
}

/// `user_id value` → `UserIdValue`.
String pascalCase(String text) => identifierWords(text).map(capitalize).join();

/// Uppercases the first character of [word] and leaves the rest as it is.
String capitalize(String word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);

import '../tokenize/words.dart';

/// `userIdValue` → `user-id-value`.
String kebabCase(String identifier) => identifierWords(identifier).join('-');

import '../tokenize/words.dart';

/// `userIdValue` → `user_id_value`.
String snakeCase(String identifier) => identifierWords(identifier).join('_');

/// `userIdValue` → `USER_ID_VALUE`.
String constantCase(String identifier) => snakeCase(identifier).toUpperCase();

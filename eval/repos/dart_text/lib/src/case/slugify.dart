import '../tokenize/words.dart';

/// Lowercases [input] and joins its words with [separator]: `Hello, World!` → `hello-world`.
String slugify(String input, {String separator = '-'}) =>
    words(input.toLowerCase().replaceAll("'", '')).join(separator);

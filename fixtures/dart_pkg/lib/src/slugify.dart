/// Lowercases [input] and joins its alphanumeric runs with hyphens.
String slugify(String input) => RegExp(
  r'[a-z0-9]+',
).allMatches(input.toLowerCase()).map((m) => m.group(0)).join('-');

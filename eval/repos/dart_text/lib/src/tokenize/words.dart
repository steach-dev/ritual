final _word = RegExp(r"[A-Za-z0-9]+(?:'[A-Za-z]+)?");

/// The words of [text]: runs of letters and digits, keeping inner apostrophes ("don't").
List<String> words(String text) => [
  for (final match in _word.allMatches(text)) match.group(0)!,
];

/// Splits an identifier such as `userIDValue` or `user_id-value` into lowercase words.
List<String> identifierWords(String identifier) {
  final spaced = identifier
      .replaceAllMapped(
        RegExp(r'([a-z0-9])([A-Z])'),
        (match) => '${match[1]} ${match[2]}',
      )
      .replaceAllMapped(
        RegExp(r'([A-Z]+)([A-Z][a-z])'),
        (match) => '${match[1]} ${match[2]}',
      );
  return [
    for (final word in words(spaced.replaceAll('_', ' '))) word.toLowerCase(),
  ];
}

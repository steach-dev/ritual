final _boundary = RegExp(r'(?<=[.!?])\s+(?=[A-Z0-9"])');

/// Splits [text] into sentences at `.`, `!` or `?` followed by whitespace and a capital.
List<String> sentences(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return const [];
  return [
    for (final sentence in trimmed.split(_boundary))
      if (sentence.trim().isNotEmpty) sentence.trim(),
  ];
}

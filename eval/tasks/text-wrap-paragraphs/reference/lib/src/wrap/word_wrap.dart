final _blankLines = RegExp(r'\n[ \t]*(?:\n[ \t]*)+');

/// Wraps [text] into lines of at most [width] characters, breaking between words. A word longer
/// than [width] gets a line of its own. Paragraphs (separated by blank lines) wrap separately,
/// with one empty line between them.
List<String> wordWrap(String text, int width) {
  if (width < 1) throw RangeError.range(width, 1, null, 'width');
  final paragraphs = [
    for (final paragraph in text.split(_blankLines))
      if (paragraph.trim().isNotEmpty) _wrapParagraph(paragraph, width),
  ];
  return [
    for (final (index, lines) in paragraphs.indexed) ...[
      if (index > 0) '',
      ...lines,
    ],
  ];
}

List<String> _wrapParagraph(String text, int width) {
  final lines = <String>[];
  var line = StringBuffer();
  for (final word
      in text.split(RegExp(r'\s+')).where((word) => word.isNotEmpty)) {
    if (line.isNotEmpty && line.length + 1 + word.length > width) {
      lines.add(line.toString());
      line = StringBuffer();
    }
    if (line.isNotEmpty) line.write(' ');
    line.write(word);
  }
  if (line.isNotEmpty) lines.add(line.toString());
  return lines;
}

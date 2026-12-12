/// Wraps [text] into lines of at most [width] characters, breaking between words. A word longer
/// than [width] gets a line of its own.
List<String> wordWrap(String text, int width) {
  if (width < 1) throw RangeError.range(width, 1, null, 'width');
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

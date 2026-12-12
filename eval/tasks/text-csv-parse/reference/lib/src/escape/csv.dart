/// One CSV field: quoted when it holds a comma, quote or line break; quotes doubled.
String csvField(String value) {
  final needsQuotes = value.contains(RegExp('[",\n\r]'));
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

/// One CSV row from [fields].
String csvRow(List<String> fields) => fields.map(csvField).join(',');

/// The fields of one CSV row, the inverse of [csvRow]. Throws [FormatException] for an
/// unclosed quote.
List<String> parseCsvRow(String row) {
  final fields = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var index = 0; index < row.length; index++) {
    final char = row[index];
    if (quoted && char == '"') {
      if (index + 1 < row.length && row[index + 1] == '"') {
        field.write('"');
        index++;
      } else {
        quoted = false;
      }
    } else if (!quoted && char == '"') {
      quoted = true;
    } else if (!quoted && char == ',') {
      fields.add(field.toString());
      field.clear();
    } else {
      field.write(char);
    }
  }
  if (quoted) throw FormatException('Unclosed quote', row);
  return fields..add(field.toString());
}

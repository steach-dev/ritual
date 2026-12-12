final _needsQuotes = RegExp(r'[",\n]');

/// Splits one CSV line into fields; quoted fields may hold commas and doubled quotes (RFC 4180).
List<String> parseCsvLine(String line) {
  final fields = <String>[];
  final field = StringBuffer();
  var quoted = false;
  for (var index = 0; index < line.length; index++) {
    final char = line[index];
    if (quoted && char == '"') {
      final doubled = index + 1 < line.length && line[index + 1] == '"';
      if (doubled) {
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
  if (quoted) throw FormatException('Unclosed quote: $line');
  return fields..add(field.toString());
}

/// Joins [fields] into one CSV line, quoting fields with commas or quotes.
String encodeCsvLine(List<String> fields) => fields.map(_quoted).join(',');

String _quoted(String field) =>
    field.contains(_needsQuotes) ? '"${field.replaceAll('"', '""')}"' : field;

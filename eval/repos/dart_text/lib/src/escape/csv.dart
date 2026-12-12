/// One CSV field: quoted when it holds a comma, quote or line break; quotes doubled.
String csvField(String value) {
  final needsQuotes = value.contains(RegExp('[",\n\r]'));
  final escaped = value.replaceAll('"', '""');
  return needsQuotes ? '"$escaped"' : escaped;
}

/// One CSV row from [fields].
String csvRow(List<String> fields) => fields.map(csvField).join(',');

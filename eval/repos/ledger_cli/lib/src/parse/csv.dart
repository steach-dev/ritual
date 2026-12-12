/// Splits one CSV line into fields. Quoted fields are not supported.
List<String> parseCsvLine(String line) => line.split(',');

/// Joins [fields] into one CSV line. A field must not contain a comma.
String encodeCsvLine(List<String> fields) {
  for (final field in fields) {
    if (field.contains(',')) {
      throw ArgumentError.value(field, 'fields', 'contains a comma');
    }
  }
  return fields.join(',');
}

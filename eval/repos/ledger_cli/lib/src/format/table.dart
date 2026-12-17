import 'dart:math';

/// A plain-text table: header row, a dash rule, then [rows]. Columns are separated by two spaces;
/// column indexes in [rightAligned] are padded on the left (for numbers).
String renderTable(
  List<String> headers,
  List<List<String>> rows, {
  Set<int> rightAligned = const {},
}) {
  final widths = [
    for (var column = 0; column < headers.length; column++)
      [
        headers[column],
        for (final row in rows) row[column],
      ].map((cell) => cell.length).reduce(max),
  ];
  String line(List<String> cells) => [
    for (var column = 0; column < cells.length; column++)
      rightAligned.contains(column)
          ? cells[column].padLeft(widths[column])
          : cells[column].padRight(widths[column]),
  ].join('  ').trimRight();
  return [
    line(headers),
    [for (final width in widths) '-' * width].join('  '),
    for (final row in rows) line(row),
  ].join('\n');
}

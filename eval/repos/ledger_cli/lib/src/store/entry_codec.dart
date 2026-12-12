import '../format/date.dart';
import '../model/entry.dart';

/// Column names of the ledger file.
const entryHeader = ['id', 'date', 'amount_cents', 'category', 'note', 'tags'];

/// [entry] as the fields of one ledger-file row; tags are sorted and joined with `;`.
List<String> entryToFields(Entry entry) => [
  '${entry.id}',
  formatDate(entry.date),
  '${entry.amountCents}',
  entry.category,
  entry.note,
  (entry.tags.toList()..sort()).join(';'),
];

/// The entry in one ledger-file row. Throws [FormatException] for a malformed row.
Entry entryFromFields(List<String> fields) {
  if (fields.length != entryHeader.length) {
    throw FormatException(
      'Expected ${entryHeader.length} fields, got ${fields.length}: $fields',
    );
  }
  return Entry(
    id: int.parse(fields[0]),
    date: DateTime.parse(fields[1]),
    amountCents: int.parse(fields[2]),
    category: fields[3],
    note: fields[4],
    tags: {
      for (final tag in fields[5].split(';'))
        if (tag.isNotEmpty) tag,
    },
  );
}

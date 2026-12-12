import 'dart:collection';

import '../format/money.dart';
import '../format/table.dart';
import '../model/currency.dart';
import '../model/entry.dart';

/// The row name for entries without tags.
const untaggedRow = '(untagged)';

/// Sum per tag, by tag name, then [untaggedRow] when any entry has no tags.
Map<String, int> tagTotals(Iterable<Entry> entries) {
  final totals = SplayTreeMap<String, int>();
  int? untagged;
  for (final entry in entries) {
    if (entry.tags.isEmpty) untagged = (untagged ?? 0) + entry.amountCents;
    for (final tag in entry.tags) {
      totals.update(
        tag,
        (total) => total + entry.amountCents,
        ifAbsent: () => entry.amountCents,
      );
    }
  }
  return {...totals, untaggedRow: ?untagged};
}

/// The table `ledger report --by tag` prints.
String tagReport(Iterable<Entry> entries, Currency currency) => renderTable(
  ['Tag', 'Total'],
  [
    for (final MapEntry(key: tag, value: total) in tagTotals(entries).entries)
      [tag, formatMoney(total, currency)],
  ],
  rightAligned: {1},
);

import '../model/currency.dart';
import '../model/entry.dart';
import 'date.dart';
import 'money.dart';
import 'table.dart';

/// The table `ledger list` prints: ID, Date, Amount, Category, Note.
String entryTable(List<Entry> entries, Currency currency) => renderTable(
  ['ID', 'Date', 'Amount', 'Category', 'Note'],
  [
    for (final entry in entries)
      [
        '${entry.id}',
        formatDate(entry.date),
        formatMoney(entry.amountCents, currency),
        entry.category,
        entry.note,
      ],
  ],
  rightAligned: {0, 2},
);

import '../format/money.dart';
import '../format/percent.dart';
import '../format/table.dart';
import '../model/currency.dart';
import '../model/entry.dart';

/// One category's expenses and its share of all expenses.
typedef CategoryShare = ({String category, int totalCents, double share});

/// Expenses per category, largest spend first; income is left out.
List<CategoryShare> categoryBreakdown(Iterable<Entry> entries) {
  final totals = <String, int>{};
  for (final entry in entries.where((entry) => entry.isExpense)) {
    totals.update(
      entry.category,
      (total) => total + entry.amountCents,
      ifAbsent: () => entry.amountCents,
    );
  }
  final all = totals.values.fold(0, (sum, total) => sum + total);
  return [
    for (final MapEntry(key: category, value: total) in totals.entries)
      (category: category, totalCents: total, share: total / all),
  ]..sort((a, b) => a.totalCents.compareTo(b.totalCents));
}

/// The table `ledger report --by category` prints.
String categoryReport(Iterable<Entry> entries, Currency currency) =>
    renderTable(
      ['Category', 'Spent', 'Share'],
      [
        for (final row in categoryBreakdown(entries))
          [
            row.category,
            formatMoney(row.totalCents, currency),
            formatPercent(row.share),
          ],
      ],
      rightAligned: {1, 2},
    );

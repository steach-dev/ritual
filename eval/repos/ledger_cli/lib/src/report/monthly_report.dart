import 'dart:collection';

import '../format/money.dart';
import '../format/table.dart';
import '../model/currency.dart';
import '../model/entry.dart';
import '../model/year_month.dart';

/// Income and expenses of one month, in cents; [expenses] is zero or negative.
class MonthTotals {
  const MonthTotals({this.income = 0, this.expenses = 0});

  final int income;
  final int expenses;

  int get net => income + expenses;

  MonthTotals plus(Entry entry) => entry.isExpense
      ? MonthTotals(income: income, expenses: expenses + entry.amountCents)
      : MonthTotals(income: income + entry.amountCents, expenses: expenses);
}

/// Totals per month, earliest month first.
SplayTreeMap<YearMonth, MonthTotals> monthlyTotals(Iterable<Entry> entries) {
  final totals = SplayTreeMap<YearMonth, MonthTotals>();
  for (final entry in entries) {
    totals.update(
      YearMonth.of(entry.date),
      (month) => month.plus(entry),
      ifAbsent: () => const MonthTotals().plus(entry),
    );
  }
  return totals;
}

/// The table `ledger report --by month` prints.
String monthlyReport(Iterable<Entry> entries, Currency currency) => renderTable(
  ['Month', 'Income', 'Expenses', 'Net'],
  [
    for (final MapEntry(key: month, value: totals) in monthlyTotals(
      entries,
    ).entries)
      [
        '$month',
        formatMoney(totals.income, currency),
        formatMoney(totals.expenses, currency),
        formatMoney(totals.net, currency),
      ],
  ],
  rightAligned: {1, 2, 3},
);

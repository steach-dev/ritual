/// One ledger line. [amountCents] is negative for an expense, positive for income.
class Entry {
  const Entry({
    required this.id,
    required this.date,
    required this.amountCents,
    required this.category,
    this.note = '',
    this.tags = const {},
  });

  final int id;

  /// A calendar day (local midnight).
  final DateTime date;
  final int amountCents;

  /// Lowercase category name.
  final String category;
  final String note;
  final Set<String> tags;

  bool get isExpense => amountCents < 0;

  @override
  String toString() => 'Entry #$id $date $amountCents $category';
}

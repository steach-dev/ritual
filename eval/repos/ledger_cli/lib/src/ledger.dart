import 'dart:math';

import 'model/entry.dart';
import 'model/entry_filter.dart';
import 'store/ledger_store.dart';

/// The entries of one ledger. Every change is saved to the store straight away.
class Ledger {
  Ledger(this._store) : _entries = _store.load();

  final LedgerStore _store;
  final List<Entry> _entries;

  /// All entries, oldest first.
  List<Entry> get entries => List.unmodifiable(_sorted());

  /// Records a new entry and returns it with its id.
  Entry add({
    required DateTime date,
    required int amountCents,
    required String category,
    String note = '',
    Set<String> tags = const {},
  }) {
    final entry = Entry(
      id: _entries.fold(0, (highest, entry) => max(highest, entry.id)) + 1,
      date: date,
      amountCents: amountCents,
      category: category,
      note: note,
      tags: tags,
    );
    _entries.add(entry);
    _store.save(_entries);
    return entry;
  }

  /// Removes entry [id]; returns it, or null when there is none.
  Entry? remove(int id) {
    final index = _entries.indexWhere((entry) => entry.id == id);
    if (index < 0) return null;
    final removed = _entries.removeAt(index);
    _store.save(_entries);
    return removed;
  }

  /// Entries matching [filter], oldest first.
  List<Entry> query(EntryFilter filter) => [
    for (final entry in _sorted())
      if (filter.matches(entry)) entry,
  ];

  /// Entries of [category], oldest first.
  @Deprecated('Use query(EntryFilter(category: category)); removed in 2.0.')
  List<Entry> entriesFor(String category) =>
      query(EntryFilter(category: category));

  /// How many entries each category has, by category name.
  Map<String, int> categoryCounts() {
    final counts = <String, int>{};
    for (final entry in _entries) {
      counts.update(entry.category, (count) => count + 1, ifAbsent: () => 1);
    }
    return Map.fromEntries(
      counts.entries.toList()..sort((a, b) => a.key.compareTo(b.key)),
    );
  }

  List<Entry> _sorted() => [..._entries]
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.id.compareTo(b.id);
    });
}

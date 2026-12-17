import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import 'support/harness.dart';

void main() {
  late MemoryStore store;
  late Ledger ledger;
  setUp(() {
    store = MemoryStore([
      entry(2, '2026-01-09', -300, 'food'),
      entry(5, '2026-01-02', 1000, 'salary'),
    ]);
    ledger = Ledger(store);
  });

  test('entries are oldest first', () {
    expect(ledger.entries.map((entry) => entry.id), [5, 2]);
  });

  test('add takes the next id and saves', () {
    final added = ledger.add(
      date: DateTime(2026, 1, 3),
      amountCents: -50,
      category: 'food',
    );
    expect(added.id, 6);
    expect(store.entries, hasLength(3));
  });

  test('remove', () {
    expect(ledger.remove(2)?.category, 'food');
    expect(ledger.remove(2), isNull);
    expect(store.entries, hasLength(1));
  });

  test('query', () {
    expect(ledger.query(const EntryFilter(category: 'food')), hasLength(1));
  });

  test('categoryCounts is sorted by name', () {
    ledger.add(date: DateTime(2026, 1, 4), amountCents: -1, category: 'food');
    expect(ledger.categoryCounts(), {'food': 2, 'salary': 1});
  });
}

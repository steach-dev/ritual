import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final groceries = entry(1, '2026-01-10', -500, 'groceries', tags: {'weekly'});

  test('from is inclusive', () {
    expect(EntryFilter(from: DateTime(2026, 1, 10)).matches(groceries), isTrue);
    expect(
      EntryFilter(from: DateTime(2026, 1, 11)).matches(groceries),
      isFalse,
    );
  });

  test('category and tag', () {
    expect(const EntryFilter(category: 'groceries').matches(groceries), isTrue);
    expect(const EntryFilter(category: 'rent').matches(groceries), isFalse);
    expect(const EntryFilter(tag: 'weekly').matches(groceries), isTrue);
  });
}

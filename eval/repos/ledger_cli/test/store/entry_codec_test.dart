import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('round-trips an entry', () {
    final original = entry(4, '2026-02-01', 2500, 'gift', tags: {'b', 'a'});
    final fields = entryToFields(original);
    expect(fields.last, 'a;b');
    final back = entryFromFields(fields);
    expect(
      [back.id, back.date, back.amountCents, back.category],
      [
        4, DateTime(2026, 2, 1), 2500, 'gift', //
      ],
    );
    expect(back.tags, {'a', 'b'});
  });

  test('rejects short rows', () {
    expect(() => entryFromFields(['1', '2026-01-01']), throwsFormatException);
  });
}

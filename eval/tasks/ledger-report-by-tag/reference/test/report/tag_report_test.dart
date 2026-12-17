import 'package:test/test.dart';
import 'package:ledger_cli/src/report/tag_report.dart';

import '../support/harness.dart';

void main() {
  test('untagged last', () {
    final totals = tagTotals([
      entry(1, '2026-01-05', -100, 'food'),
      entry(2, '2026-01-06', -200, 'food', tags: {'b', 'a'}),
    ]);
    expect(totals.keys, ['a', 'b', '(untagged)']);
  });
}

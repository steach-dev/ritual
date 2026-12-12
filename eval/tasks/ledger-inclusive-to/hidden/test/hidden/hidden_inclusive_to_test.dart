import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  final last = entry(2, '2026-01-31', -200, 'food', note: 'last-of-january');
  final next = entry(3, '2026-02-01', -300, 'food', note: 'first-of-february');

  test('to is inclusive', () {
    expect(EntryFilter(to: DateTime(2026, 1, 31)).matches(last), isTrue);
    expect(EntryFilter(to: DateTime(2026, 1, 31)).matches(next), isFalse);
  });

  test('list --to includes that day', () async {
    final harness = Harness(
      entries: [
        entry(1, '2026-01-30', -100, 'food', note: 'thirtieth'),
        last,
        next,
      ],
    );
    await harness.run(['list', '--to', '2026-01-31']);
    expect(harness.out.toString(), contains('last-of-january'));
    expect(harness.out.toString(), isNot(contains('first-of-february')));
  });
}

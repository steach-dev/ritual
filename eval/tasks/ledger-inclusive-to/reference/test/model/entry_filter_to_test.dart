import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('to is inclusive', () {
    final last = entry(1, '2026-01-31', -200, 'food');
    expect(EntryFilter(to: DateTime(2026, 1, 31)).matches(last), isTrue);
  });
}

import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('load returns a copy', () {
    final store = MemoryStore([entry(1, '2026-01-01', 100, 'gift')]);
    store.load().clear();
    expect(store.load(), hasLength(1));
  });
}

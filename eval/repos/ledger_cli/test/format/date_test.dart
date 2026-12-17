import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('pads month and day', () {
    expect(formatDate(DateTime(2026, 1, 5)), '2026-01-05');
  });
}

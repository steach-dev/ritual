import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('one decimal', () {
    expect(formatPercent(0.425), '42.5%');
    expect(formatPercent(1), '100.0%');
  });
}

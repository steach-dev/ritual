import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('splits plain fields', () {
    expect(parseCsvLine('1,2026-01-05,-1250,food,,'), [
      '1', '2026-01-05', '-1250', 'food', '', '', //
    ]);
  });

  test('joins plain fields', () {
    expect(encodeCsvLine(['a', 'b', '']), 'a,b,');
  });
}

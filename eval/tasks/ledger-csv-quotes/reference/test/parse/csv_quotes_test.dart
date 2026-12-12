import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('round-trips quoted fields', () {
    final fields = ['a, b', 'say "hi"'];
    expect(parseCsvLine(encodeCsvLine(fields)), fields);
  });
}

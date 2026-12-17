import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

void main() {
  test('aligns columns, right-aligns numbers', () {
    final table = renderTable(
      ['Name', 'Qty'],
      [
        ['apples', '3'],
        ['kiwi', '12'],
      ],
      rightAligned: {1},
    );
    expect(table, 'Name    Qty\n------  ---\napples    3\nkiwi     12');
  });
}

import 'dart:io';

import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  test('encode quotes commas and quotes only', () {
    expect(
      encodeCsvLine(['x', 'a, b', 'say "hi"', '']),
      'x,"a, b","say ""hi""",',
    );
  });

  test('parse reads quoted fields', () {
    expect(parseCsvLine('1,"a, b","say ""hi""",'), [
      '1',
      'a, b',
      'say "hi"',
      '',
    ]);
  });

  test('store round-trips notes', () {
    final dir = Directory.systemTemp.createTempSync('ledger_quotes_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final store = CsvStore(File('${dir.path}/ledger.csv'));
    store.save([
      entry(1, '2026-01-05', -4200, 'food', note: 'Dinner, "Luigi\'s"'),
    ]);
    expect(store.load().single.note, 'Dinner, "Luigi\'s"');
  });
}

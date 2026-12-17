import 'dart:io';

import 'package:ledger_cli/ledger_cli.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('ledger_'));
  tearDown(() => dir.deleteSync(recursive: true));

  test('a missing file is an empty ledger', () {
    expect(CsvStore(File('${dir.path}/none.csv')).load(), isEmpty);
  });

  test('saves and loads entries', () {
    final store = CsvStore(File('${dir.path}/sub/ledger.csv'));
    store.save([entry(1, '2026-01-05', -1250, 'food', note: 'Market')]);
    final loaded = store.load().single;
    expect([loaded.id, loaded.amountCents, loaded.note], [1, -1250, 'Market']);
  });
}

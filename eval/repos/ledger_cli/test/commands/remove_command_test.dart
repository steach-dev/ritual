import 'package:args/command_runner.dart';
import 'package:test/test.dart';

import '../support/harness.dart';

void main() {
  late Harness harness;
  setUp(
    () => harness = Harness(entries: [entry(3, '2026-01-05', -100, 'food')]),
  );

  test('removes by id', () async {
    await harness.run(['remove', '3']);
    expect(harness.store.entries, isEmpty);
    expect(harness.lines.single, 'Removed #3.');
  });

  test('unknown id is a usage error', () {
    expect(harness.run(['remove', '9']), throwsA(isA<UsageException>()));
  });
}

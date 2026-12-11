@Tags(['slow'])
library;

import 'dart:io';

import 'package:test/test.dart';

import 'helpers/fixtures.dart';

void main() {
  test('fixtureNames matches the directories on disk', () {
    final onDisk =
        Directory('fixtures')
            .listSync()
            .whereType<Directory>()
            .map((d) => d.uri.pathSegments[d.uri.pathSegments.length - 2])
            .toList()
          ..sort();
    expect(onDisk, fixtureNames);
  });

  for (final name in fixtureNames) {
    test('$name: own tests pass', () async {
      final r = await runFixtureTests(name);
      expect(r.exitCode, 0, reason: '${r.stdout}\n${r.stderr}');
    }, timeout: const Timeout(Duration(minutes: 3)));
  }
}

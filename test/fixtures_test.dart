@Tags(['slow'])
library;

import 'dart:io';

import 'package:test/test.dart';

import 'helpers/fixtures.dart';

void main() {
  group('Given the fixtures directory', () {
    group('When its subdirectories are listed', () {
      late List<String> onDisk;
      setUp(
        () => onDisk =
            Directory('fixtures')
                .listSync()
                .whereType<Directory>()
                .map(
                  (dir) =>
                      dir.uri.pathSegments[dir.uri.pathSegments.length - 2],
                )
                .toList()
              ..sort(),
      );

      test('Then they match fixtureNames, so no fixture goes untested', () {
        expect(onDisk, fixtureNames);
      });
    });
  });

  for (final name in fixtureNames) {
    group('Given the $name fixture', () {
      group('When its own test suite runs', () {
        late ProcessResult result;
        setUp(() async => result = await runFixtureTests(name));

        test('Then it exits 0', () {
          expect(
            result.exitCode,
            0,
            reason: '${result.stdout}\n${result.stderr}',
          );
        });
      }, timeout: const Timeout(Duration(minutes: 3)));
    });
  }
}

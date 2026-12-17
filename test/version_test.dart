import 'dart:io';

import 'package:ritual/src/version.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

void main() {
  group('Given the package pubspec', () {
    late Object? declared;
    setUp(() {
      declared = loadYaml(File('pubspec.yaml').readAsStringSync());
    });
    group('When its version is compared with the reported one', () {
      late Object? version;
      setUp(() => version = (declared! as YamlMap)['version']);
      test('Then they match', () => expect(ritualVersion, version));
    });
  });
}

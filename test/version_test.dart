import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/version.dart';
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

  group('Given the plugin manifest', () {
    late Object? manifest;
    setUp(() {
      manifest = jsonDecode(
        File('plugin/.claude-plugin/plugin.json').readAsStringSync(),
      );
    });
    group('When its version is compared with the reported one', () {
      late Object? version;
      setUp(() => version = (manifest! as Map)['version']);
      test('Then they match', () => expect(version, ritualVersion));
    });
  });

  group('Given the README', () {
    late String readme;
    setUp(() => readme = File('README.md').readAsStringSync());
    group('When its status line is read', () {
      late String? version;
      setUp(() {
        version = RegExp(
          r'^Version (\d+\.\d+\.\d+)\.',
          multiLine: true,
        ).firstMatch(readme)?[1];
      });
      test('Then it names the reported version', () {
        expect(version, ritualVersion);
      });
    });
  });
}

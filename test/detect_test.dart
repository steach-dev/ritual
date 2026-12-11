import 'dart:convert';
import 'dart:io';

import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';

void main() {
  group('detect() on fixtures matches the golden profile', () {
    for (final name in fixtureNames) {
      test(name, () {
        final actual =
            '${const JsonEncoder.withIndent('  ').convert(detect(fixtureDir(name)).toJson())}\n';
        final golden = File('test/goldens/profile_$name.json');
        if (Platform.environment['UPDATE_GOLDENS'] == '1') {
          golden
            ..createSync(recursive: true)
            ..writeAsStringSync(actual);
        }
        expect(actual, golden.readAsStringSync());
      });
    }
  });

  group('detect() rules', () {
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('ritual_detect_'));
    tearDown(() => temp.deleteSync(recursive: true));

    ProjectProfile detectWith(String pubspec, {List<String> files = const []}) {
      File('${temp.path}/pubspec.yaml').writeAsStringSync(pubspec);
      for (final path in files) {
        File('${temp.path}/$path').createSync(recursive: true);
      }
      return detect(temp);
    }

    test('flutter without lib/main.dart is a flutter_package', () {
      final profile = detectWith(
        'name: pkg\ndependencies:\n  flutter:\n    sdk: flutter\n',
      );
      expect(profile.kind, ProjectKind.flutterPackage);
      expect(profile.packages, isEmpty, reason: 'SDK deps are not packages');
    });

    test('dart_frog takes precedence over shelf and makes a dart_server', () {
      final profile = detectWith(
        'name: api\ndependencies:\n  shelf: ^1.4.0\n  dart_frog: ^1.0.0\n',
      );
      expect(profile.kind, ProjectKind.dartServer);
      expect(profile.frameworks[FrameworkCategory.server], Framework.dartFrog);
    });

    test('jaspr makes a dart_web', () {
      final profile = detectWith(
        'name: site\ndependencies:\n  jaspr: ^0.20.0\n',
      );
      expect(profile.kind, ProjectKind.dartWeb);
    });

    test('workspace members and build.yaml are reported', () {
      final profile = detectWith(
        'name: root\nworkspace:\n  - packages/app\n',
        files: ['build.yaml'],
      );
      expect(profile.kind, ProjectKind.dartPackage);
      expect(profile.workspace, ['packages/app']);
      expect(profile.hasBuildYaml, isTrue);
    });

    test('codegen needs build_runner plus a recognized builder', () {
      final builderOnly = detectWith(
        'name: models\ndev_dependencies:\n  freezed: ^3.0.0\n',
      );
      expect(builderOnly.builders, [CodegenBuilder.freezed]);
      expect(builderOnly.usesCodegen, isFalse);

      final withRunner = detectWith(
        'name: models\ndev_dependencies:\n  freezed: ^3.0.0\n  build_runner: ^2.4.0\n',
      );
      expect(withRunner.usesCodegen, isTrue);
    });

    test('a directory without pubspec.yaml throws FileSystemException', () {
      expect(() => detect(temp), throwsA(isA<FileSystemException>()));
    });
  });

  group('Toolchain.resolve', () {
    late Directory temp;
    setUp(() => temp = Directory.systemTemp.createTempSync('ritual_fvm_'));
    tearDown(() => temp.deleteSync(recursive: true));

    test('without FVM config, commands come from PATH', () {
      final toolchain = Toolchain.resolve(temp);
      expect(toolchain.viaFvm, isFalse);
      expect(toolchain.dart, ['dart']);
    });

    test('.fvmrc in a parent directory pins a nested member', () {
      File('${temp.path}/.fvmrc').writeAsStringSync('{"flutter": "3.50.2"}');
      final member = Directory('${temp.path}/packages/app')
        ..createSync(recursive: true);
      final toolchain = Toolchain.resolve(member);
      expect(toolchain.fvmVersion, '3.50.2');
      expect(toolchain.flutter, ['fvm', 'flutter']);
    });

    test('legacy .fvm/fvm_config.json is read', () {
      File('${temp.path}/.fvm/fvm_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"flutterSdkVersion": "3.44.0"}');
      expect(Toolchain.resolve(temp).fvmVersion, '3.44.0');
    });
  });

  group('sdkProblems', () {
    test('satisfied pubspec and lockfile constraints report nothing', () {
      expect(
        sdkProblems('Dart', '3.14.2', ['^3.9.0', '>=3.13.0 <4.0.0', null]),
        isEmpty,
      );
    });

    test('lockfile constraint stricter than pubspec is caught', () {
      expect(sdkProblems('Dart', '3.12.0', ['^3.9.0', '>=3.13.0 <4.0.0']), [
        'Dart 3.12.0 does not satisfy >=3.13.0 <4.0.0',
      ]);
    });

    test('unknown or non-semver versions are reported, not crashed on', () {
      expect(sdkProblems('Flutter', null, ['>=3.47.0']), [
        'could not determine the Flutter version',
      ]);
      expect(
        sdkProblems('Flutter', 'stable', ['>=3.47.0']).single,
        contains('is not semver'),
      );
    });

    test('no constraints means nothing to check', () {
      expect(sdkProblems('Dart', null, [null]), isEmpty);
    });
  });
}

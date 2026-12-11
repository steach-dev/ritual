import 'dart:convert';
import 'dart:io';

import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

void main() {
  for (final name in fixtureNames) {
    group('Given the $name fixture', () {
      group('When it is detected', () {
        late String profileJson;
        setUp(
          () => profileJson =
              '${const JsonEncoder.withIndent('  ').convert(detect(fixtureDir(name)).toJson())}\n',
        );

        test('Then the profile equals test/goldens/profile_$name.json', () {
          final golden = File('test/goldens/profile_$name.json');
          if (Platform.environment['UPDATE_GOLDENS'] == '1') {
            golden
              ..createSync(recursive: true)
              ..writeAsStringSync(profileJson);
          }
          expect(profileJson, golden.readAsStringSync());
        });
      });
    });
  }

  group('Given a pubspec on the flutter SDK without lib/main.dart', () {
    final project = _givenProject(
      'name: pkg\ndependencies:\n  flutter:\n    sdk: flutter\n',
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then its kind is flutter_package', () {
        expect(profile().kind, ProjectKind.flutterPackage);
      });
      test('Then the flutter SDK is not listed as a pub package', () {
        expect(profile().packages, isNot(contains('flutter')));
      });
    });
  });

  group('Given a pubspec depending on both shelf and dart_frog', () {
    final project = _givenProject(
      'name: api\ndependencies:\n  shelf: ^1.4.0\n  dart_frog: ^1.0.0\n',
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then its kind is dart_server', () {
        expect(profile().kind, ProjectKind.dartServer);
      });
      test('Then dart_frog wins the server category over shelf', () {
        expect(
          profile().frameworks[FrameworkCategory.server],
          Framework.dartFrog,
        );
      });
    });
  });

  group('Given a pubspec depending on jaspr', () {
    final project = _givenProject(
      'name: site\ndependencies:\n  jaspr: ^0.20.0\n',
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then its kind is dart_web', () {
        expect(profile().kind, ProjectKind.dartWeb);
      });
    });
  });

  group('Given a pub workspace root with a build.yaml', () {
    final project = _givenProject(
      'name: root\nworkspace:\n  - packages/app\n',
      files: ['build.yaml'],
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then the workspace members are listed', () {
        expect(profile().workspace, ['packages/app']);
      });
      test('Then the build.yaml is reported', () {
        expect(profile().hasBuildYaml, isTrue);
      });
    });
  });

  group('Given freezed as a dev dependency without build_runner', () {
    final project = _givenProject(
      'name: models\ndev_dependencies:\n  freezed: ^3.0.0\n',
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then freezed is recognized as a builder', () {
        expect(profile().builders, [CodegenBuilder.freezed]);
      });
      test('Then codegen is not enabled', () {
        expect(profile().usesCodegen, isFalse);
      });
    });
  });

  group('Given freezed and build_runner as dev dependencies', () {
    final project = _givenProject(
      'name: models\ndev_dependencies:\n  freezed: ^3.0.0\n  build_runner: ^2.4.0\n',
    );
    group('When it is detected', () {
      final profile = _whenDetected(project);

      test('Then codegen is enabled', () {
        expect(profile().usesCodegen, isTrue);
      });
    });
  });

  group('Given a directory without pubspec.yaml', () {
    final project = tempDirPerTest('ritual_detect_');
    group('When it is detected', () {
      test('Then a FileSystemException is thrown', () {
        expect(() => detect(project()), throwsA(isA<FileSystemException>()));
      });
    });
  });

  group('Given a directory with no FVM config above it', () {
    final project = tempDirPerTest('ritual_fvm_');
    group('When the toolchain is resolved', () {
      late Toolchain toolchain;
      setUp(() => toolchain = Toolchain.resolve(project()));

      test('Then dart runs from PATH', () {
        expect(toolchain.dart, ['dart']);
      });
    });
  });

  group(
    'Given an .fvmrc pinning 3.50.2 in the parent of a workspace member',
    () {
      final root = tempDirPerTest('ritual_fvm_');
      late Directory member;
      setUp(() {
        File(
          '${root().path}/.fvmrc',
        ).writeAsStringSync('{"flutter": "3.50.2"}');
        member = Directory('${root().path}/packages/app')
          ..createSync(recursive: true);
      });
      group('When the member toolchain is resolved', () {
        late Toolchain toolchain;
        setUp(() => toolchain = Toolchain.resolve(member));

        test('Then the pinned version is 3.50.2', () {
          expect(toolchain.fvmVersion, '3.50.2');
        });
        test('Then flutter runs through fvm', () {
          expect(toolchain.flutter, ['fvm', 'flutter']);
        });
      });
    },
  );

  group('Given a legacy .fvm/fvm_config.json pinning 3.44.0', () {
    final root = tempDirPerTest('ritual_fvm_');
    setUp(
      () => File('${root().path}/.fvm/fvm_config.json')
        ..createSync(recursive: true)
        ..writeAsStringSync('{"flutterSdkVersion": "3.44.0"}'),
    );
    group('When the toolchain is resolved', () {
      late Toolchain toolchain;
      setUp(() => toolchain = Toolchain.resolve(root()));

      test('Then the pinned version is 3.44.0', () {
        expect(toolchain.fvmVersion, '3.44.0');
      });
    });
  });

  group('Given Dart 3.14.2', () {
    group(
      'When checked against pubspec ^3.9.0 and lockfile >=3.13.0 <4.0.0',
      () {
        late List<String> problems;
        setUp(
          () => problems = sdkProblems('Dart', '3.14.2', [
            '^3.9.0',
            '>=3.13.0 <4.0.0',
          ]),
        );

        test('Then no problems are reported', () {
          expect(problems, isEmpty);
        });
      },
    );
  });

  group('Given Dart 3.12.0', () {
    group(
      'When checked against pubspec ^3.9.0 and lockfile >=3.13.0 <4.0.0',
      () {
        late List<String> problems;
        setUp(
          () => problems = sdkProblems('Dart', '3.12.0', [
            '^3.9.0',
            '>=3.13.0 <4.0.0',
          ]),
        );

        test('Then only the lockfile constraint is reported', () {
          expect(problems, ['Dart 3.12.0 does not satisfy >=3.13.0 <4.0.0']);
        });
      },
    );
  });

  group('Given a Flutter version that could not be determined', () {
    group('When checked against >=3.47.0', () {
      late List<String> problems;
      setUp(() => problems = sdkProblems('Flutter', null, ['>=3.47.0']));

      test('Then the unknown version is reported', () {
        expect(problems, ['could not determine the Flutter version']);
      });
    });
  });

  group('Given a non-semver Flutter version "stable"', () {
    group('When checked against >=3.47.0', () {
      late List<String> problems;
      setUp(() => problems = sdkProblems('Flutter', 'stable', ['>=3.47.0']));

      test('Then it is reported as uncheckable instead of throwing', () {
        expect(problems.single, contains('is not semver'));
      });
    });
  });

  group('Given no SDK constraints', () {
    group('When an unknown version is checked', () {
      late List<String> problems;
      setUp(() => problems = sdkProblems('Dart', null, [null]));

      test('Then nothing is reported', () {
        expect(problems, isEmpty);
      });
    });
  });
}

/// Given-step: a temp project holding [pubspec] and empty [files], rebuilt for every test.
Directory Function() _givenProject(
  String pubspec, {
  List<String> files = const [],
}) {
  final project = tempDirPerTest('ritual_detect_');
  setUp(() {
    File('${project().path}/pubspec.yaml').writeAsStringSync(pubspec);
    for (final path in files) {
      File('${project().path}/$path').createSync(recursive: true);
    }
  });
  return project;
}

/// When-step: detects [project] before every test of the enclosing group.
ProjectProfile Function() _whenDetected(Directory Function() project) {
  late ProjectProfile profile;
  setUp(() => profile = detect(project()));
  return () => profile;
}

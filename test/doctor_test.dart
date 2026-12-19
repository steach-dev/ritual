import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/doctor.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/doctor/doctor.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

void main() {
  group(
    'Given flutter_riverpod_app and a toolchain on Dart 3.12.0 / Flutter 3.44.0',
    () {
      final toolchain = _ReportingToolchain(dart: '3.12.0', flutter: '3.44.0');

      group('When it is diagnosed', () {
        final report = _whenDiagnosed('flutter_riverpod_app', toolchain);

        test('Then both lockfile SDK violations are reported', () {
          expect(report().problems, [
            'Dart 3.12.0 does not satisfy >=3.13.0 <4.0.0',
            'Flutter 3.44.0 does not satisfy >=3.47.0',
          ]);
        });
      });

      group('When the doctor command runs', () {
        final run = _whenDoctorRuns(
          () => fixtureDir('flutter_riverpod_app').path,
          toolchain,
        );

        test('Then it exits 1', () {
          expect(run().exitCode, 1);
        });
      });
    },
  );

  group('Given dart_pkg and a toolchain on Dart 3.14.2', () {
    final toolchain = _ReportingToolchain(dart: '3.14.2', flutter: '0.0.1');

    group('When it is diagnosed', () {
      final report = _whenDiagnosed('dart_pkg', toolchain);

      test('Then no problems are reported', () {
        expect(report().problems, isEmpty);
      });
      test('Then Flutter is not queried for a pure Dart project', () {
        expect(report().flutterVersion, isNull);
      });
    });

    group('When the doctor command runs', () {
      final run = _whenDoctorRuns(() => fixtureDir('dart_pkg').path, toolchain);

      test('Then it exits 0', () {
        expect(run().exitCode, 0, reason: run().output);
      });
    });
  });

  group('Given a Dart package and a machine without git or claude', () {
    group('When it is diagnosed', () {
      late DoctorReport report;
      setUp(
        () async => report = await diagnose(
          fixtureDir('dart_pkg'),
          _ReportingToolchain(dart: '3.14.2'),
          hasTool: (_) => false,
        ),
      );

      test('Then only git is reported as a problem', () {
        expect(report.problems, ['git is not on PATH']);
      });
    });
  });

  group('Given a Dart package whose runs use Codex', () {
    group('When it is diagnosed', () {
      late DoctorReport report;
      setUp(
        () async => report = await diagnose(
          fixtureDir('dart_pkg'),
          _ReportingToolchain(dart: '3.14.2'),
          hasTool: (_) => true,
          runner: RunnerKind.codex,
        ),
      );

      test('Then all supported agent CLIs are checked', () {
        expect(
          report.tools.keys.map((tool) => tool.executable),
          containsAll(['git', 'claude', 'codex', 'agy']),
        );
      });

      test('Then toText prints a human-readable healthy summary', () {
        expect(
          report.toText(),
          allOf(
            contains('Project:    dart_pkg'),
            contains('Status:     healthy'),
          ),
        );
      });
    });
  });

  group('Given a directory without pubspec.yaml', () {
    final project = tempDirPerTest('ritual_doctor_');
    group('When the doctor command runs', () {
      final run = _whenDoctorRuns(
        () => project().path,
        _ReportingToolchain(dart: '3.14.2'),
      );

      test('Then it exits 66 (EX_NOINPUT)', () {
        expect(run().exitCode, 66);
      });
      test('Then the error names the missing pubspec.yaml', () {
        expect(run().errors, contains('No pubspec.yaml'));
      });
    });
  });

  group('Given a Dart package with a project skill missing `prevents`', () {
    final project = tempDirPerTest('ritual_doctor_');
    setUp(() {
      File(
        '${project().path}/pubspec.yaml',
      ).writeAsStringSync('name: pkg\nenvironment:\n  sdk: ^3.0.0\n');
      Directory('${project().path}/.ritual/skills').createSync(recursive: true);
      File('${project().path}/.ritual/skills/broken.md').writeAsStringSync(
        '---\nname: broken\nstages: [implement]\nmax_tokens: 100\n---\nBody.\n',
      );
    });

    group('When it is diagnosed', () {
      late DoctorReport report;
      setUp(
        () async => report = await diagnose(
          project(),
          _ReportingToolchain(dart: '3.14.2'),
          hasTool: (_) => true,
        ),
      );

      test('Then the skill and its missing key are a problem', () {
        expect(report.problems, [
          startsWith('.ritual/skills/broken.md: prevents'),
        ]);
      });
    });
  });

  group('Given a pre-null-safety package and a current toolchain', () {
    final project = tempDirPerTest('ritual_doctor_');
    setUp(
      () => File('${project().path}/pubspec.yaml').writeAsStringSync(
        'name: old\nenvironment:\n  sdk: ">=2.10.0 <3.0.0"\n',
      ),
    );

    group('When it is diagnosed', () {
      late DoctorReport report;
      setUp(
        () async => report = await diagnose(
          project(),
          _ReportingToolchain(dart: '3.14.2'),
        ),
      );

      test('Then it is reported as unsupported with a migration path', () {
        expect(report.problems, anyElement(contains('dart migrate')));
      });
    });
  });
}

/// A toolchain that reports fixed versions instead of running dart/fvm.
class _ReportingToolchain extends Toolchain {
  _ReportingToolchain({required String dart, String? flutter})
    : _dart = dart,
      _flutter = flutter;

  final String _dart;
  final String? _flutter;

  @override
  Future<String?> dartVersion(Directory root) async => _dart;

  @override
  Future<String?> flutterVersion(Directory root) async => _flutter;
}

/// When-step: diagnoses the [fixture] with [toolchain] before every test of the group.
DoctorReport Function() _whenDiagnosed(String fixture, Toolchain toolchain) {
  late DoctorReport report;
  setUp(
    () async => report = await diagnose(
      fixtureDir(fixture),
      toolchain,
      hasTool: (_) => true,
    ),
  );
  return () => report;
}

typedef _DoctorRun = ({int exitCode, String output, String errors});

/// When-step: runs `ritual doctor --project <project>` with [toolchain] before every test of the group.
_DoctorRun Function() _whenDoctorRuns(
  String Function() projectPath,
  Toolchain toolchain,
) {
  late _DoctorRun run;
  setUp(() async {
    final output = StringBuffer();
    final errors = StringBuffer();
    final runner = CommandRunner<int>('ritual', 'test')
      ..addCommand(
        DoctorCommand(
          resolveToolchain: (_) => toolchain,
          hasTool: (_) => true,
          out: output,
          err: errors,
        ),
      );
    final exitCode = await runner.run([
      'doctor', '--project', projectPath(), //
    ]);
    run = (exitCode: exitCode!, output: '$output', errors: '$errors');
  });
  return () => run;
}

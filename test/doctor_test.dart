import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual/src/commands/doctor.dart';
import 'package:ritual/src/toolchain/toolchain.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

void main() {
  group(
    'Given flutter_riverpod_app and a toolchain on Dart 3.12.0 / Flutter 3.44.0',
    () {
      group('When doctor runs', () {
        final run = _whenDoctorRuns(
          () => fixtureDir('flutter_riverpod_app').path,
          _ReportingToolchain(dart: '3.12.0', flutter: '3.44.0'),
        );

        test('Then it exits 1', () {
          expect(run().exitCode, 1);
        });
        test('Then both lockfile SDK violations are reported', () {
          expect(_toolchainReport(run())['problems'], [
            'Dart 3.12.0 does not satisfy >=3.13.0 <4.0.0',
            'Flutter 3.44.0 does not satisfy >=3.47.0',
          ]);
        });
      });
    },
  );

  group('Given dart_pkg and a toolchain on Dart 3.14.2', () {
    group('When doctor runs', () {
      final run = _whenDoctorRuns(
        () => fixtureDir('dart_pkg').path,
        _ReportingToolchain(dart: '3.14.2', flutter: '0.0.1'),
      );

      test('Then it exits 0', () {
        expect(run().exitCode, 0, reason: '${_toolchainReport(run())}');
      });
      test('Then Flutter is not queried for a pure Dart project', () {
        expect(_toolchainReport(run())['flutter'], isNull);
      });
    });
  });

  group('Given a directory without pubspec.yaml', () {
    final project = tempDirPerTest('ritual_doctor_');
    group('When doctor runs', () {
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

typedef _DoctorRun = ({int exitCode, String output, String errors});

/// When-step: runs `ritual doctor <project>` with [toolchain] before every test of the group.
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
          out: output,
          err: errors,
        ),
      );
    final exitCode = await runner.run(['doctor', projectPath()]);
    run = (exitCode: exitCode!, output: '$output', errors: '$errors');
  });
  return () => run;
}

Map<String, Object?> _toolchainReport(_DoctorRun run) =>
    (jsonDecode(run.output) as Map<String, Object?>)['toolchain']!
        as Map<String, Object?>;

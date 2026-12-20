import 'dart:convert';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/audit.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

typedef _AuditRun = ({int exitCode, String out});

Future<_AuditRun> _audit(String root, [List<String> extra = const []]) async {
  final out = StringBuffer();
  final exitCode =
      await (CommandRunner<int>('ritual', '')
            ..addCommand(AuditCommand(out: out, err: out)))
          .run(['audit', '--project', root, ...extra]);
  return (exitCode: exitCode ?? 0, out: out.toString());
}

void main() {
  group(
    'Given a Flutter project with pre-existing layer, style, quality, and test debt',
    () {
      final project = tempDirPerTest('ritual_audit_');
      setUp(() {
        copyFixture('flutter_riverpod_app', project());
        writeFile(project(), 'ritual.yaml', '''
version: 1
layers:
  - name: presentation
    paths: ["lib/features/*/presentation/**"]
    may_import: [domain, core]
  - name: domain
    paths: ["lib/features/*/domain/**"]
    may_import: [core]
  - name: data
    paths: ["lib/features/*/data/**"]
    may_import: [domain, core]
  - name: core
    paths: ["lib/core/**"]
rules:
  - id: no-print
    paths: ["lib/**"]
    forbid_call: ["print"]
    message: "Use AppLogger instead of print()."
''');
        writeFile(project(), 'lib/features/profile/presentation/debt.dart', '''
import 'package:flutter/material.dart';

class DebtBox extends StatelessWidget {
  const DebtBox({super.key});

  @override
  Widget build(BuildContext context) {
    print('debug');
    return Container(color: const Color(0xFF123456));
  }
}
''');
      });

      group('When `ritual audit --json` runs', () {
        late _AuditRun run;
        late Map<String, Object?> json;
        setUp(() async {
          run = await _audit(project().path, ['--json']);
          json = jsonDecode(run.out) as Map<String, Object?>;
        });

        test(
          'Then it exits 0 and reports layer, rule, style, and untested debt',
          () {
            expect(run.exitCode, 0);
            final counts = json['counts']! as Map<String, Object?>;
            expect(counts['layer'], greaterThan(0));
            expect(counts['rule'], greaterThan(0));
            expect(counts['style'], greaterThan(0));
            expect(counts['untested_file'], greaterThan(0));
          },
        );
      });

      group('When `ritual audit --fail-on-debt` runs', () {
        late _AuditRun run;
        setUp(
          () async => run = await _audit(project().path, ['--fail-on-debt']),
        );

        test('Then it exits 1 and prints a categorized summary', () {
          expect(run.exitCode, 1);
          expect(run.out, contains('Audit found '));
          expect(run.out, contains('[rule]'));
          expect(run.out, contains('[style]'));
        });
      });
    },
  );

  group(
    'Given a clean Dart package where all public files are covered by tests',
    () {
      final project = tempDirPerTest('ritual_audit_clean_');
      setUp(() => copyFixture('dart_pkg', project()));

      group('When `ritual audit --fail-on-debt` runs', () {
        late _AuditRun run;
        setUp(
          () async => run = await _audit(project().path, ['--fail-on-debt']),
        );

        test('Then it exits 0 and reports Audit clean', () {
          expect(run.exitCode, 0, reason: run.out);
          expect(run.out, contains('Audit clean'));
        });
      });
    },
  );
}

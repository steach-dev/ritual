import 'dart:io';

import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/codegen_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _model = 'lib/src/models/note.spy.yaml';

/// G1 with a codegen command that always succeeds, so only the migration check can fail it.
Future<GateResult> _codegen(Directory root) async {
  final results = await runGatesAt(root, [
    const CodegenGate(['true']),
  ], baseline: AnalyzerBaseline.empty);
  return results.single;
}

void main() {
  group('Given a committed Serverpod package with a table model', () {
    final project = tempDirPerTest('ritual_serverpod_');
    setUp(() async {
      writeFile(
        project(),
        'pubspec.yaml',
        'name: notes_server\nenvironment:\n  sdk: ^3.9.0\n',
      );
      writeFile(project(), _model, 'class: Note\ntable: note\n');
      await resolveAndCommit(project());
    });

    group('When a field is added without a migration', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _model,
          'class: Note\ntable: note\nfields:\n  title: String\n',
        );
        result = await _codegen(project());
      });

      test('Then G1 fails naming the model', () {
        expect(result.failures.map((failure) => (failure.file, failure.code)), [
          (_model, 'missing_migration'),
        ]);
      });
    });

    group('When a field is added with its migration', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _model,
          'class: Note\ntable: note\nfields:\n  title: String\n',
        );
        writeFile(project(), 'migrations/20261217/migration.sql', 'ALTER;\n');
        result = await _codegen(project());
      });

      test('Then G1 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });
  });
}

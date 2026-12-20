@TestOn('!windows')
library;

import 'dart:io';

import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/compose.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

/// Passes only if the fake `docker` had already been asked to bring the services up.
class _NeedsServices implements Gate {
  @override
  GateId get id => GateId.tests;

  @override
  Future<GateResult> run(GateContext context) async => GateResult(
    id,
    readFile(context.root, 'docker.log').contains('compose up')
        ? Verdict.pass
        : Verdict.fail,
  );
}

Future<GateResult> _run(Directory root) async {
  final results = await runGatesAt(root, [
    ComposeGate(_NeedsServices(), docker: const ['sh', 'docker.sh']),
  ], baseline: AnalyzerBaseline.empty);
  return results.single;
}

void main() {
  group('Given a project with a compose file', () {
    final project = tempDirPerTest('ritual_compose_gate_');
    setUp(() async {
      writeFile(project(), 'pubspec.yaml', 'name: app\n');
      writeFile(project(), 'compose.yaml', 'services: {}\n');
    });

    group('When the services start', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'docker.sh', 'echo "\$*" >> docker.log\n');
        await commitAll(project());
        result = await _run(project());
      });

      test('Then the wrapped gate runs with them up', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When the services fail to start', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'docker.sh',
          'if [ "\$2" = up ]; then exit 1; fi\n',
        );
        await commitAll(project());
        result = await _run(project());
      });

      test('Then the gate fails as services not started', () {
        expect(result.failures.single.code, 'services_not_started');
      });
    });
  });
}

import 'dart:io';

import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/live_gate.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _png = [137, 80, 78, 71];

Future<GateResult> _live(Directory root, List<String> errors) async {
  final gate = LiveGate(detect(root), [
    (name: 'CounterPage', isNew: false),
  ], (_) async => (errors: errors, screenshot: _png));
  final results = await runGatesAt(root, [
    gate,
  ], baseline: AnalyzerBaseline.empty);
  return results.single;
}

void main() {
  group('Given a committed Flutter fixture with a macos folder', () {
    final project = tempDirPerTest('ritual_live_');
    setUp(() async {
      copyFixture('flutter_bloc_app', project());
      writeFile(project(), 'macos/.keep', '');
      await resolveAndCommit(project());
    });

    group('When the launched app throws', () {
      late GateResult result;
      setUp(
        () async => result = await _live(project(), [
          'Bad state: seeded\n#0 main (package:app/main.dart:4)',
        ]),
      );

      test('Then G12 fails with the first line of the error', () {
        expect(result.failures.single.code, 'Bad state: seeded');
      });
    });

    group('When the launched app runs cleanly', () {
      setUp(() => _live(project(), []));

      test('Then the screenshot is kept for the bundle', () {
        expect(
          File('${project().path}/$liveScreenshotPath').readAsBytesSync(),
          _png,
        );
      });
    });
  }, testOn: 'mac-os');
}

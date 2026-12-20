@TestOn('!windows')
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/task.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _contract = '''
id: shout
kind: feature
goal: Add shout.
acceptance:
  - id: A1
    text: shout uppercases its input.
    verify: unit_test
scope:
  allow: ["lib/**", "test/**"]
''';

/// A stand-in agent: records its arguments in `args.txt` next to itself, writes [contract] as
/// the intake agent would, then exits.
File _fakeAgent(Directory bin, String contract) =>
    File('${bin.path}/claude')..writeAsStringSync(
      '#!/bin/sh\nprintf \'%s\\n\' "\$@" > "${bin.path}/args.txt"\n'
      'mkdir -p .ritual/tasks/shout\n'
      "cat > .ritual/tasks/shout/contract.yaml <<'EOF'\n${contract}EOF\n",
    );

void main() {
  group(
    'Given the Dart package fixture and an agent that writes a contract',
    () {
      final project = tempDirPerTest('ritual_intake_project_');
      final bin = tempDirPerTest('ritual_intake_bin_');
      late StringBuffer out;
      setUp(() async {
        copyFixture('dart_pkg', project());
        out = StringBuffer();
        await runOrThrow(bin(), 'chmod', [
          '+x',
          _fakeAgent(bin(), _contract).path,
        ]);
      });

      Future<int?> taskNew(String claude) =>
          (CommandRunner<int>('ritual', '')..addCommand(
                TaskCommand(out: out, err: out, agentExecutable: claude),
              ))
              .run([
                'task', 'new', 'shout', 'Add shout', '--agent', //
                '--project', project().path,
              ]);

      group('When task new runs the agent', () {
        late int? exitCode;
        setUp(() async => exitCode = await taskNew('${bin().path}/claude'));

        test('Then the contract it wrote is checked valid', () {
          expect(exitCode, 0, reason: '$out');
        });
      });

      group('When the agent writes a contract without a scope', () {
        late int? exitCode;
        setUp(() async {
          _fakeAgent(bin(), _contract.split('scope:').first);
          exitCode = await taskNew('${bin().path}/claude');
        });

        test('Then task new exits invalid', () {
          expect(exitCode, 65, reason: '$out');
        });
      });

      group('When the project runs Codex and task new runs the agent', () {
        setUp(() async {
          writeFile(
            project(),
            'ritual.yaml',
            'version: 1\nrunner:\n  kind: codex\n',
          );
          await taskNew('${bin().path}/claude');
        });

        test('Then the skill is passed as Codex developer instructions', () {
          expect(
            readFile(bin(), 'args.txt'),
            contains('developer_instructions="---\\nname: ritual-intake'),
          );
        });
      });

      group('When task new cannot start the agent', () {
        late int? exitCode;
        setUp(() async => exitCode = await taskNew('${bin().path}/missing'));

        test('Then it exits unavailable', () {
          expect(exitCode, 69, reason: '$out');
        });
      });
    },
  );
}

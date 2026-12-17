import 'dart:convert';
import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/task.dart';
import 'package:ritual_cli/src/intake/intake.dart';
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

/// A stand-in for `claude`: writes [contract] as the intake agent would, then exits.
File _fakeAgent(Directory bin, String contract) => File('${bin.path}/claude')
  ..writeAsStringSync(
    '#!/bin/sh\nmkdir -p .ritual/tasks/shout\n'
    "cat > .ritual/tasks/shout/contract.yaml <<'EOF'\n${contract}EOF\n",
  );

void main() {
  group('Given a project whose .mcp.json already has another server', () {
    final root = tempDirPerTest('ritual_intake_');
    setUp(
      () => writeFile(
        root(),
        '.mcp.json',
        '{"mcpServers": {"figma": {"command": "figma-mcp"}}}',
      ),
    );

    group('When intake is installed', () {
      late Map<String, Object?> servers;
      setUp(() {
        installIntake(root(), 'skill');
        servers =
            (jsonDecode(readFile(root(), '.mcp.json'))
                    as Map<String, Object?>)['mcpServers']!
                as Map<String, Object?>;
      });

      test('Then the ritual server joins the existing one', () {
        expect(servers.keys, ['figma', 'ritual']);
      });
    });
  });

  group('Given a project whose .mcp.json starts ritual its own way', () {
    final root = tempDirPerTest('ritual_intake_');
    const custom =
        '{"mcpServers": {"ritual": {"command": "fvm", "args": ["dart", "run", "ritual", "mcp"]}}}';
    setUp(() => writeFile(root(), '.mcp.json', custom));

    group('When intake is installed', () {
      setUp(() => installIntake(root(), 'skill'));

      test('Then its ritual entry is kept', () {
        expect(readFile(root(), '.mcp.json'), custom);
      });
    });
  });

  group('Given a project whose .mcp.json is not valid JSON', () {
    final root = tempDirPerTest('ritual_intake_');
    setUp(() => writeFile(root(), '.mcp.json', '{"mcpServers": '));

    group('When intake is installed', () {
      setUp(() => installIntake(root(), 'skill'));

      test('Then the file is left as it was', () {
        expect(readFile(root(), '.mcp.json'), '{"mcpServers": ');
      });
    });
  });

  group('Given a project with its own ritual-intake skill', () {
    final root = tempDirPerTest('ritual_intake_');
    setUp(
      () => writeFile(
        root(),
        '.claude/skills/ritual-intake/SKILL.md',
        'my edited skill',
      ),
    );

    group('When intake is installed', () {
      setUp(() => installIntake(root(), 'shipped skill'));

      test('Then the edited skill is kept', () {
        expect(
          readFile(root(), '.claude/skills/ritual-intake/SKILL.md'),
          'my edited skill',
        );
      });
    });
  });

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
          (CommandRunner<int>(
            'ritual',
            '',
          )..addCommand(TaskCommand(out: out, err: out, claude: claude))).run([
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

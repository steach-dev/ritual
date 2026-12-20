@Tags(['slow'])
@TestOn('!windows')
@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/run.dart';
import 'package:ritual_cli/src/run/orchestrator.dart';
import 'package:ritual_cli/src/run/run_state.dart';
import 'package:ritual_cli/src/runner/fake_runner.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

const _task = 'shout';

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
gates: [guard, analyze, tests, contract]
''';

Map<String, Object?> _plan({
  String file = 'lib/src/shout.dart',
  String reuse = 'slugify',
}) => {
  'steps': ['Add shout and its test.'],
  'files_to_change': <String>[],
  'files_to_create': [file, 'test/shout_test.dart'],
  'reuse': [
    {'symbol': reuse, 'file': 'lib/src/slugify.dart'},
  ],
  'tests': [
    {
      'criterion': 'A1',
      'file': 'test/shout_test.dart',
      'name': 'A1: shout uppercases',
    },
  ],
  'risks': <String>[],
};

const _shout = 'String shout(String text) => text.toUpperCase();\n';
const _brokenShout = 'String shout(String text) => 42;\n';
const _wrongShout = 'String shout(String text) => text;\n';
const _test = '''
import 'package:dart_pkg/src/shout.dart';
import 'package:test/test.dart';

const name = 'A1: shout uppercases';

void main() {
  test(name, () {
    expect(shout('hi'), 'HI');
  });
}
''';

FakeStep _implement(String shout) => FakeStep(
  edits: {'lib/src/shout.dart': shout, 'test/shout_test.dart': _test},
);

FakeStep _repair(String shout) =>
    FakeStep(edits: {'lib/src/shout.dart': shout});

final _planStep = FakeStep(output: _plan());

FakeStep _review([List<Map<String, Object?>> findings = const []]) =>
    FakeStep(output: {'findings': findings});

const _blocking = {
  'criterion': 'A1',
  'severity': 'blocking',
  'file': 'lib/src/shout.dart',
  'line': 1,
  'text': 'shout keeps surrounding whitespace.',
};

Future<RunState> _run(
  Directory root,
  FakeRunner runner, {
  bool resume = false,
  AbortSignal? abort,
}) => Orchestrator(
  runner: runner,
  root: root,
  task: _task,
  abort: abort,
).run(resume: resume);

void main() {
  group(
    'Given a ritual.yaml that names a runner model, and a skill missing a key',
    () {
      final project = tempDirPerTest('ritual_model_');
      setUp(() async {
        copyFixture('dart_pkg', project());
        writeFile(
          project(),
          '.ritual/skills/broken.md',
          '---\nname: broken\nstages: [implement]\nmax_tokens: 100\n---\nBody.\n',
        );
        writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
        writeFile(
          project(),
          'ritual.yaml',
          'version: 1\nrunner:\n  model: test-model\n',
        );
        writeFile(project(), '.ritual/tasks/$_task/contract.yaml', _contract);
        writeFile(
          project(),
          '.ritual/claude',
          '#!/bin/sh\necho "\$@" >> "\$0.args"\nexit 1\n',
        );
        await Process.run('chmod', ['+x', '${project().path}/.ritual/claude']);
        await resolveAndCommit(project());
      });

      group('When ritual run starts Claude Code', () {
        final out = StringBuffer();
        setUp(() async {
          out.clear();
          await (CommandRunner<int>('ritual', '')..addCommand(
                RunCommand(
                  executable: '${project().path}/.ritual/claude',
                  out: out,
                  err: out,
                ),
              ))
              .run(['run', _task, '--project', project().path]);
        });

        test('Then it passes the model', () {
          expect(
            readFile(project(), '.ritual/claude.args'),
            contains('--model test-model'),
          );
        });

        test('Then it warns that the skill was not loaded', () {
          expect(
            '$out',
            contains('Skill not loaded: .ritual/skills/broken.md: prevents'),
          );
        });
      });
    },
  );

  group('Given a committed Dart package with a task contract', () {
    final project = tempDirPerTest('ritual_run_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      writeFile(project(), '.gitignore', '.dart_tool/\n.ritual/\n');
      writeFile(project(), '.ritual/tasks/$_task/contract.yaml', _contract);
      await resolveAndCommit(project());
    });

    group('When ritual run gets a correct implementation first try', () {
      late int? exitCode;
      final out = StringBuffer();
      setUp(() async {
        final runner = FakeRunner([_planStep, _implement(_shout), _review()]);
        exitCode =
            await (CommandRunner<int>('ritual', '')
                  ..addCommand(RunCommand(runner: runner, out: out, err: out)))
                .run(['run', _task, '--project', project().path]);
      });

      test('Then it exits 0', () {
        expect(exitCode, 0, reason: '$out');
      });

      test('Then the bundle cites the passing A1 test as evidence', () {
        expect(
          readFile(project(), '.ritual/runs/$_task/1/bundle.md'),
          contains('`A1: shout uppercases` (test/shout_test.dart) | pass'),
        );
      });

      test('Then the run branch head is the commit of the task', () async {
        final log = await Process.run('git', [
          'log', '-1', '--format=%B', 'ritual/$_task', //
        ], workingDirectory: project().path);
        expect(log.stdout, contains('ritual: Add shout.'));
      });
    });

    group('When the first two attempts fail differently, then pass', () {
      late RunState state;
      setUp(() async {
        state = await _run(
          project(),
          FakeRunner([
            _planStep,
            _implement(_brokenShout),
            _repair(_wrongShout),
            _repair(_shout),
            _review(),
          ]),
        );
      });

      test('Then the run is green after 2 repair rounds', () {
        expect((state.status, state.repairRounds), (RunStatus.green, 2));
      });
    });

    group('When a repair leaves the same failure', () {
      late RunState state;
      setUp(() async {
        state = await _run(
          project(),
          FakeRunner([_planStep, _implement(_wrongShout), const FakeStep()]),
        );
      });

      test('Then the run is blocked for repeating its failure', () {
        expect(state.reason, startsWith('same failure twice'));
      });
    });

    group('When the plan stage spends more than the run budget', () {
      late FakeRunner runner;
      late RunState state;
      setUp(() async {
        runner = FakeRunner([
          FakeStep(output: _plan(), usage: const StageUsage(costUsd: 6)),
        ]);
        state = await _run(project(), runner);
      });

      test('Then the run is blocked on the budget before implementing', () {
        expect(state.reason, startsWith('run budget spent'));
      });
    });

    group('When the planner reuses a project symbol with a note after it', () {
      late RunState state;
      setUp(() async {
        final runner = FakeRunner([
          FakeStep(output: _plan(reuse: 'slugify (its separator option)')),
          _implement(_shout),
          _review(),
        ]);
        state = await _run(project(), runner);
      });

      test('Then the plan is accepted and the run goes green', () {
        expect(state.status, RunStatus.green, reason: state.reason);
      });
    });

    group(
      'When the planner twice reuses a member of a symbol the project lacks',
      () {
        late RunState state;
        setUp(() async {
          final missing = FakeStep(output: _plan(reuse: 'Nope.call'));
          state = await _run(project(), FakeRunner([missing, missing]));
        });

        test('Then the run is blocked naming the missing symbol', () {
          expect(
            state.reason,
            contains('reuse Nope.call: no such symbol in the project'),
          );
        });
      },
    );

    group('When the planner twice plans a file outside the scope', () {
      late FakeRunner runner;
      late RunState state;
      setUp(() async {
        final outside = FakeStep(output: _plan(file: 'bin/shout.dart'));
        runner = FakeRunner([outside, outside]);
        state = await _run(project(), runner);
      });

      test('Then the run is blocked on the invalid plan', () {
        expect(state.reason, startsWith('plan invalid twice'));
      });

      test('Then the second plan prompt carries the first errors', () {
        expect(
          runner.requests.last.prompt,
          contains('bin/shout.dart: outside the task scope'),
        );
      });
    });

    group('When a run killed after planning is resumed', () {
      late FakeRunner resumed;
      late RunState state;
      setUp(() async {
        await expectLater(
          _run(project(), FakeRunner([_planStep])),
          throwsStateError,
        );
        resumed = FakeRunner([_implement(_shout), _review()]);
        state = await _run(project(), resumed, resume: true);
      });

      test('Then it finishes green without planning again', () {
        expect(
          [state.status, for (final request in resumed.requests) request.stage],
          [RunStatus.green, Stage.implement, Stage.review],
        );
      });
    });

    group('When the review has a blocking finding', () {
      late FakeRunner runner;
      late RunState state;
      setUp(() async {
        runner = FakeRunner([
          _planStep,
          _implement(_shout),
          _review([_blocking]),
          _repair(_shout),
        ]);
        state = await _run(project(), runner);
      });

      test('Then one repair round follows and no second review', () {
        expect(
          [state.status, for (final request in runner.requests) request.stage],
          [
            RunStatus.green,
            Stage.plan,
            Stage.implement,
            Stage.review,
            Stage.repair,
          ],
        );
      });

      test('Then the repair prompt carries the finding', () {
        expect(
          runner.requests.last.prompt,
          contains('shout keeps surrounding whitespace.'),
        );
      });
    });

    group('When the reviewer twice answers outside the findings schema', () {
      late RunState state;
      setUp(() async {
        const invalid = FakeStep(output: {'verdict': 'fine'});
        state = await _run(
          project(),
          FakeRunner([_planStep, _implement(_shout), invalid, invalid]),
        );
      });

      test('Then the run is blocked on the invalid review', () {
        expect(
          state.reason,
          startsWith('review failed twice: invalid findings'),
        );
      });
    });

    group('When the run is interrupted before its first step', () {
      late FakeRunner runner;
      late RunState state;
      setUp(() async {
        runner = FakeRunner([]);
        state = await _run(
          project(),
          runner,
          abort: AbortSignal()..requested = true,
        );
      });

      test('Then it stops as aborted without calling the agent', () {
        expect((state.status, runner.requests.length), (RunStatus.aborted, 0));
      });
    });
  });
}

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/task.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/contract/contract_check.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

/// A contract for the riverpod fixture that every check accepts.
const _valid = '''
id: profile-avatar
kind: feature
goal: Users can change their avatar from the profile screen.
acceptance:
  - id: A1
    text: Tapping the avatar opens the picker.
    verify: widget_test
  - id: A2
    text: Upload failure shows a SnackBar.
    verify: widget_test
  - id: A3
    text: The avatar looks right.
    verify: review
scope:
  allow: ["lib/features/profile/**", "test/features/profile/**"]
  deny_new_dependencies: true
ui_targets: [ProfileScreen, {new: AvatarPicker}]
probes:
  - {run: "dart run tool/smoke.dart", exit: 0, stdout_contains: ok}
http_probes:
  - method: POST
    path: /avatar
    json: {size: 64}
    expect: {status: 201, json_subset: {size: 64}}
gates: default
budget: {repair_rounds: 3}
''';

List<String> _paths(List<Object> errors) => [
  for (final error in errors) '$error'.split(':').first,
];

List<String> _parseErrors(String text) => switch (parseContract(text)) {
  ContractInvalid(:final errors) => _paths(errors),
  ContractParsed() => const [],
};

void main() {
  group('Given the valid contract text', () {
    group('When it is parsed, written back and parsed again', () {
      late Map<String, Object?> first;
      late Map<String, Object?> second;
      setUp(() {
        final parsed = (parseContract(_valid) as ContractParsed).contract;
        first = parsed.toJson();
        second = (parseContract(contractToYaml(parsed)) as ContractParsed)
            .contract
            .toJson();
      });

      test('Then nothing is lost', () {
        expect(second, first);
      });
    });
  });

  group('Given contract texts with one structural mistake each', () {
    for (final (mistake, text, path) in [
      (
        'an empty scope',
        _valid.replaceFirst(RegExp(r'allow: \[.*\]'), 'allow: []'),
        'scope.allow',
      ),
      (
        'an unknown verify kind',
        _valid.replaceFirst('verify: review', 'verify: manual'),
        'acceptance[2].verify',
      ),
      (
        'a duplicate criterion id',
        _valid.replaceFirst('id: A2', 'id: A1'),
        'acceptance[1].id',
      ),
      (
        'an unknown gate',
        _valid.replaceFirst('gates: default', 'gates: [analyze, lint]'),
        'gates[1]',
      ),
    ]) {
      group('When the one with $mistake is parsed', () {
        late List<String> paths;
        setUp(() => paths = _parseErrors(text));

        test('Then exactly that path is reported', () {
          expect(paths, [path]);
        });
      });
    }
  });

  group('Given a copy of the riverpod fixture', () {
    final dir = tempDirPerTest('ritual_contract_');
    late OpenProject project;
    setUp(() {
      copyFixture('flutter_riverpod_app', dir());
      project = openProject(dir());
    });

    List<String> checked(String text) =>
        _paths(checkContractText(text, project).errors);

    for (final (problem, text, path) in [
      ('none', _valid, null),
      (
        'two of three criteria review-only',
        _valid.replaceFirst('verify: widget_test', 'verify: review'),
        'acceptance',
      ),
      (
        'a probe criterion with no probe',
        _valid.replaceFirst('verify: widget_test', 'verify: probe'),
        'acceptance[0].verify',
      ),
      (
        'an http_probe criterion in a Flutter app',
        _valid.replaceFirst('verify: widget_test', 'verify: http_probe'),
        'acceptance[0].verify',
      ),
      (
        'a misspelled scope folder',
        _valid.replaceFirst(
          'lib/features/profile/**',
          'lib/featres/profile/**',
        ),
        'scope.allow[0]',
      ),
      (
        'an unknown UI target not marked new',
        _valid.replaceFirst('{new: AvatarPicker}', 'AvatarPicker'),
        'ui_targets[1]',
      ),
    ]) {
      group('When a contract with $problem is checked', () {
        late List<String> paths;
        setUp(() => paths = checked(text));

        test('Then the problems reported are ${path ?? 'none'}', () {
          expect(paths, [?path]);
        });
      });
    }
  });

  group('Given a copy of dart_pkg (no Flutter)', () {
    final dir = tempDirPerTest('ritual_contract_pkg_');
    setUp(() => copyFixture('dart_pkg', dir()));

    group('When a contract with a widget_test criterion is checked', () {
      late List<String> paths;
      setUp(
        () => paths = _paths(
          checkContractText(
            'id: slug\nkind: fix\ngoal: Keep digits.\n'
            'acceptance:\n  - {id: A1, text: Digits stay, verify: widget_test}\n'
            'scope: {allow: ["lib/**"]}\n',
            openProject(dir()),
          ).errors,
        ),
      );

      test('Then the criterion is reported as unprovable here', () {
        expect(paths, ['acceptance[0].verify']);
      });
    });
  });

  group('Given a copy of the riverpod fixture and the task command', () {
    final dir = tempDirPerTest('ritual_task_');
    late StringBuffer out;
    late StringBuffer err;
    setUp(() {
      copyFixture('flutter_riverpod_app', dir());
      out = StringBuffer();
      err = StringBuffer();
    });

    Future<int?> task(List<String> arguments) async =>
        (CommandRunner<int>('ritual', '')
              ..addCommand(TaskCommand(out: out, err: err)))
            .run(['task', ...arguments, '--project', dir().path]);

    group('When a draft is created and checked', () {
      late int? exitCode;
      setUp(() async {
        await task(['new', 'avatar', 'Show the avatar']);
        exitCode = await task(['check', 'avatar']);
      });

      test('Then the check fails until criteria and scope are added', () {
        expect(exitCode, 65, reason: '$err');
      });
    });

    group('When the same task is created twice', () {
      late int? exitCode;
      setUp(() async {
        await task(['new', 'avatar', 'Show the avatar']);
        exitCode = await task(['new', 'avatar', 'Again']);
      });

      test('Then the second one refuses to overwrite', () {
        expect(exitCode, 73);
      });
    });

    group('When feedback is added to a valid contract', () {
      late String written;
      setUp(() async {
        contractFile(dir(), 'profile-avatar')
          ..createSync(recursive: true)
          ..writeAsStringSync(_valid);
        await task(['revise', 'profile-avatar', 'Round the avatar corners']);
        written = contractFile(dir(), 'profile-avatar').readAsStringSync();
      });

      test('Then the contract keeps it as a note', () {
        expect(written, contains('notes:\n  - "Round the avatar corners"'));
      });
    });
  });
}

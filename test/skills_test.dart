import 'dart:io';

import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

Future<Map<String, Skill>> _shipped() async =>
    loadSkills(await shippedSkillsDir()).skills;

Future<List<String>> _selected(String fixture, Stage stage) async => [
  for (final skill in selectSkills(
    detect(fixtureDir(fixture)),
    stage,
    shipped: await _shipped(),
  ))
    skill.name,
];

Skill _skill(String frontMatter, [String body = 'Guidance.']) =>
    parseSkill('---\n$frontMatter\n---\n$body').skill!;

void main() {
  group('Given the skills shipped with Ritual', () {
    group('When they are loaded', () {
      late ({Map<String, Skill> skills, List<String> errors}) loaded;
      setUp(() async => loaded = loadSkills(await shippedSkillsDir()));

      test(
        'Then every file parses, names what it prevents and fits max_tokens',
        () {
          expect(loaded.errors, isEmpty);
        },
      );

      test('Then they are the eleven shipped skills', () {
        expect(loaded.skills.keys.toList()..sort(), [
          'bloc-9', 'codegen', 'dart-frog', 'dart-idioms', 'dart-testing', //
          'flutter-testing', 'flutter-ui-judgment', 'flutter-widgets',
          'go-router', 'riverpod-3', 'shelf',
        ]);
      });
    });
  });

  group('Given a skill file with one flaw per field', () {
    group('When it is parsed', () {
      late List<String> errors;
      setUp(
        () => errors = [
          for (final error in parseSkill(
            '---\nname: broken\nstages: [plan, deploy]\nprevents: ""\n'
            'max_tokens: 2\napplies_when: {dependency: x, version: "not a range"}\n'
            '---\nThis body is longer than two tokens.',
          ).errors)
            '$error',
        ],
      );

      test('Then each flaw is reported at its path', () {
        expect(errors, [
          'body: ~9 tokens, over max_tokens 2',
          'applies_when.version: Could not parse version "not a range". '
              'Unknown text at "not a range".',
          'stages[1]: expected one of: plan, implement, repair, review, got deploy',
          'prevents: name the failure this prevents',
        ]);
      });
    });

    group('When a file has no front matter', () {
      late List<String> errors;
      setUp(
        () => errors = [
          for (final error in parseSkill('# Just prose').errors) '$error',
        ],
      );

      test('Then it is rejected', () {
        expect(errors, ['no front matter']);
      });
    });
  });

  group('Given the fixtures and the shipped skills', () {
    for (final (fixture, stage, expected) in [
      (
        'flutter_riverpod_app',
        Stage.implement,
        [
          'codegen', 'dart-idioms', 'flutter-testing', 'flutter-ui-judgment', //
          'flutter-widgets', 'go-router', 'riverpod-3',
        ],
      ),
      (
        'flutter_riverpod_app',
        Stage.review,
        [
          'dart-idioms', 'flutter-ui-judgment', 'flutter-widgets', //
          'go-router', 'riverpod-3',
        ],
      ),
      (
        'flutter_bloc_app',
        Stage.plan,
        [
          'bloc-9', 'dart-idioms', 'flutter-testing', 'flutter-ui-judgment', //
        ],
      ),
      (
        'shelf_server',
        Stage.implement,
        [
          'dart-idioms', 'dart-testing', 'shelf', //
        ],
      ),
      (
        'dart_frog_server',
        Stage.implement,
        [
          'dart-frog', 'dart-idioms', 'dart-testing', //
        ],
      ),
      ('dart_pkg', Stage.repair, ['dart-idioms', 'dart-testing']),
    ]) {
      group('When skills are selected for $fixture at ${stage.name}', () {
        late List<String> names;
        setUp(() async => names = await _selected(fixture, stage));

        test('Then exactly ${expected.join(', ')} load', () {
          expect(names, expected);
        });
      });
    }
  });

  group('Given the riverpod fixture, which resolves flutter_riverpod 3.x', () {
    final profile = detect(fixtureDir('flutter_riverpod_app'));

    group('When a skill requires flutter_riverpod 4', () {
      late List<Skill> selected;
      setUp(
        () => selected = selectSkills(
          profile,
          Stage.plan,
          shipped: {
            'riverpod-4': _skill(
              'name: riverpod-4\n'
              'applies_when: {dependency: flutter_riverpod, version: ">=4.0.0"}\n'
              'stages: [plan]\nprevents: x\nmax_tokens: 100',
            ),
          },
        ),
      );

      test('Then it is not selected', () {
        expect(selected, isEmpty);
      });
    });

    group('When the project overrides riverpod-3 in .ritual/skills', () {
      final dir = tempDirPerTest('ritual_skills_');
      late List<Skill> selected;
      setUp(() async {
        File('${dir().path}/riverpod-3.md').writeAsStringSync(
          '---\nname: riverpod-3\n'
          'applies_when: {dependency: flutter_riverpod}\n'
          'stages: [plan]\nprevents: "Our team rule"\nmax_tokens: 100\n'
          '---\nUse our AppNotifier base class.',
        );
        selected = selectSkills(
          profile,
          Stage.plan,
          shipped: await _shipped(),
          project: loadSkills(dir()).skills,
        );
      });

      test("Then the project's version replaces the shipped one", () {
        expect(
          [
            for (final skill in selected)
              if (skill.name == 'riverpod-3') skill.body,
          ],
          ['Use our AppNotifier base class.'],
        );
      });
    });

    group('When frameworkOverrides chooses bloc over riverpod', () {
      late List<String> names;
      setUp(() async {
        names = [
          for (final skill in selectSkills(
            profile,
            Stage.implement,
            shipped: await _shipped(),
            frameworkOverrides: const {FrameworkCategory.state: Framework.bloc},
          ))
            skill.name,
        ];
      });

      test('Then riverpod-3 is excluded by the override', () {
        expect(names, isNot(contains('riverpod-3')));
      });
    });
  });

  group('Given a hooks_riverpod project with no pubspec.lock', () {
    final dir = tempDirPerTest('ritual_nolock_');
    setUp(() {
      File('${dir().path}/pubspec.yaml').writeAsStringSync(
        'name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n'
        '  hooks_riverpod: ^3.0.0\n',
      );
    });

    group('When interactive skills are selected (stage null)', () {
      late List<String> names;
      setUp(() async {
        names = [
          for (final skill in selectSkills(
            detect(dir()),
            null,
            shipped: await _shipped(),
          ))
            skill.name,
        ];
      });

      test('Then riverpod-3 matches without pubspec.lock', () {
        expect(names, contains('riverpod-3'));
      });
    });
  });
}

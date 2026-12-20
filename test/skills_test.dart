import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/bundled_skills.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/temp_dir.dart';

Map<String, Skill> _shipped() => loadBundledSkills().skills;

List<String> _selected(String fixture, Stage stage) => [
  for (final skill in selectSkills(
    detect(fixtureDir(fixture)),
    stage,
    shipped: _shipped(),
  ))
    skill.name,
];

Skill _skill(String frontMatter, [String body = 'Guidance.']) =>
    parseSkill('---\n$frontMatter\n---\n$body').skill!;

void main() {
  group('Given the skills shipped with Ritual', () {
    group('When they are loaded', () {
      late ({Map<String, Skill> skills, List<String> errors}) loaded;
      late Map<String, String> diskFiles;
      setUp(() {
        loaded = loadBundledSkills();
        diskFiles = {
          for (final file
              in Directory('lib/skills').listSync().whereType<File>().where(
                (file) => file.path.endsWith('.md'),
              ))
            pathlib.basename(file.path): file.readAsStringSync(),
        };
      });

      test(
        'Then every file parses, names what it prevents and fits max_tokens',
        () {
          expect(loaded.errors, isEmpty);
        },
      );

      test('Then embedded skills stay byte-identical to lib/skills/*.md', () {
        expect(bundledSkillFiles, diskFiles);
      });

      test('Then all 21 ecosystem skills are bundled', () {
        expect(loaded.skills.keys.toList()..sort(), [
          'auto-route',
          'bloc-9',
          'codegen',
          'dart-frog',
          'dart-idioms',
          'dart-testing',
          'di-get-it',
          'drift-2',
          'flutter-mvvm',
          'flutter-testing',
          'flutter-ui-judgment',
          'flutter-widgets',
          'forui',
          'go-router',
          'jaspr',
          'mix',
          'riverpod-2',
          'riverpod-3',
          'serverpod',
          'shad',
          'shelf',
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
        setUp(() => names = _selected(fixture, stage));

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
          shipped: _shipped(),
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
      setUp(() {
        names = [
          for (final skill in selectSkills(
            profile,
            Stage.implement,
            shipped: _shipped(),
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
      setUp(() {
        names = [
          for (final skill in selectSkills(
            detect(dir()),
            null,
            shipped: _shipped(),
          ))
            skill.name,
        ];
      });

      test(
        'Then riverpod-3 matches without pubspec.lock and riverpod-2 does not duplicate',
        () {
          expect(names, contains('riverpod-3'));
          expect(names, isNot(contains('riverpod-2')));
        },
      );
    });
  });

  group(
    'Given a project resolved on flutter_riverpod 2.6.1, drift, and auto_route',
    () {
      final dir = tempDirPerTest('ritual_eco_skills_');
      setUp(() {
        File('${dir().path}/pubspec.yaml').writeAsStringSync(
          'name: demo\ndependencies:\n  flutter:\n    sdk: flutter\n'
          '  flutter_riverpod: ^2.6.0\n  drift: ^2.20.0\n  auto_route: ^9.0.0\n',
        );
        File('${dir().path}/pubspec.lock').writeAsStringSync('''
packages:
  flutter_riverpod:
    dependency: "direct main"
    version: "2.6.1"
  drift:
    dependency: "direct main"
    version: "2.20.0"
  auto_route:
    dependency: "direct main"
    version: "9.2.2"
''');
      });

      group('When interactive skills are selected', () {
        late List<String> names;
        setUp(() {
          names = [
            for (final skill in selectSkills(
              detect(dir()),
              null,
              shipped: _shipped(),
            ))
              skill.name,
          ];
        });

        test(
          'Then riverpod-2, drift-2, and auto-route load without riverpod-3',
          () {
            expect(names, containsAll(['riverpod-2', 'drift-2', 'auto-route']));
            expect(names, isNot(contains('riverpod-3')));
          },
        );
      });
    },
  );
}

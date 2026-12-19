import 'dart:io';

import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

const _goal = 'show the profile avatar on the profile screen';

/// Ten button widgets: two more than the packer includes as full text.
const _buttonStyles = [
  'Primary', 'Secondary', 'Icon', 'Text', 'Outlined', //
  'Filled', 'Elevated', 'Floating', 'Toggle', 'Radio',
];

void main() {
  group('Given a copy of the riverpod fixture', () {
    final project = tempDirPerTest('ritual_context_');
    setUp(() => copyFixture('flutter_riverpod_app', project()));

    group('When the same goal is packed twice (fresh index, then cached)', () {
      late String first;
      late String second;
      setUp(() {
        first = buildPack(openProject(project()), _goal).toMarkdown();
        second = buildPack(openProject(project()), _goal).toMarkdown();
      });

      test('Then both packs are byte-identical', () {
        expect(second, first);
      });
    });

    group('When a goal about the profile avatar is packed', () {
      late String pack;
      setUp(() => pack = buildPack(openProject(project()), _goal).toMarkdown());

      test('Then the pack equals test/goldens/context_riverpod_profile.md', () {
        expectGolden(pack, 'test/goldens/context_riverpod_profile.md');
      });
      test('Then no generated file is packed', () {
        expect(pack, isNot(contains('.freezed.dart\n\n```')));
      });
    });

    group('When packed with a budget one token below the full pack', () {
      late ContextPack full;
      late ContextPack trimmed;
      setUp(() {
        final opened = openProject(project());
        full = buildPack(opened, _goal);
        trimmed = buildPack(opened, _goal, budgetTokens: full.tokens - 1);
      });

      test('Then the lowest-priority block is the one dropped', () {
        expect(trimmed.blocks, full.blocks.sublist(0, trimmed.blocks.length));
      });
      test('Then the pack fits the budget', () {
        expect(trimmed.tokens, lessThanOrEqualTo(full.tokens - 1));
      });
    });

    group('When packed with a budget too small for anything but the goal', () {
      late ContextPack pack;
      setUp(
        () => pack = buildPack(openProject(project()), _goal, budgetTokens: 1),
      );

      test('Then only the goal is kept', () {
        expect(pack.blocks.map((block) => block.section), [PackSection.goal]);
      });
    });
  });

  group('Given more files matching the goal than fit as full text', () {
    final project = tempDirPerTest('ritual_context_');
    setUp(() {
      File('${project().path}/pubspec.yaml').writeAsStringSync('name: app\n');
      for (final style in _buttonStyles) {
        File('${project().path}/lib/${style.toLowerCase()}_button.dart')
          ..createSync(recursive: true)
          ..writeAsStringSync('class ${style}Button {}\n');
      }
    });

    group('When a goal about buttons is packed', () {
      late ContextPack pack;
      setUp(
        () => pack = buildPack(openProject(project()), 'restyle every button'),
      );

      test(
        'Then the files beyond the full-text limit are offered for reuse',
        () {
          expect(
            pack.blocks
                .where((block) => block.section == PackSection.reuse)
                .length,
            2,
          );
        },
      );
    });
  });

  group('Given a project with an AGENTS.md', () {
    final project = tempDirPerTest('ritual_context_');
    setUp(() {
      File('${project().path}/pubspec.yaml').writeAsStringSync('name: app\n');
      File(
        '${project().path}/AGENTS.md',
      ).writeAsStringSync('Always use go_router.\n');
    });

    group('When any goal is packed', () {
      late String pack;
      setUp(
        () => pack = buildPack(
          openProject(project()),
          'add settings',
        ).toMarkdown(),
      );

      test('Then its instructions are part of the project rules', () {
        expect(pack, contains('From AGENTS.md:\n\nAlways use go_router.'));
      });
    });
  });
}

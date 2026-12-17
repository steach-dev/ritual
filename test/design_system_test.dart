import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

/// [project] with the design system `ritual init` proposes for it switched on.
OpenProject _withProposedDesignSystem(OpenProject project) => (
  root: project.root,
  profile: project.profile,
  config: RitualConfig(
    ui: UiConfig(
      designSystem: proposeDesignSystem(project.profile, project.index),
    ),
  ),
  parser: project.parser,
  index: project.index,
);

DesignCatalog _catalog(Directory root) {
  final project = _withProposedDesignSystem(openProject(root));
  return DesignCatalog.of(project.config, project.index)!;
}

void main() {
  group('Given a copy of the in-house design-system fixture', () {
    final project = tempDirPerTest('ritual_design_');
    setUp(() => copyFixture('flutter_design_system_app', project()));

    group('When its design-system catalog is read', () {
      late Map<String, String> wrapMap;
      setUp(() => wrapMap = _catalog(project()).wrapMap);

      test('Then each component maps from the framework widget it wraps', () {
        expect(wrapMap, {'Card': 'AppCard', 'FilledButton': 'AppButton'});
      });
    });

    group('When the tests covering the app_ui button are looked up', () {
      late Set<String> tests;
      setUp(
        () =>
            tests = openProject(project()).index
                .testsFor('packages/app_ui/lib/src/widgets/app_button.dart'),
      );

      test(
        'Then the app test that reaches it through package:app_ui is found',
        () {
          expect(tests, {'test/home_screen_test.dart'});
        },
      );
    });

    group('When a UI goal is packed', () {
      late String pack;
      setUp(
        () => pack = buildPack(
          _withProposedDesignSystem(openProject(project())),
          'add a cancel action to the home screen',
        ).toMarkdown(),
      );

      test(
        'Then the rules tell the agent to use AppButton over FilledButton',
        () {
          expect(pack, contains('- Use AppButton, not FilledButton directly.'));
        },
      );
    });
  });

  group('Given a copy of the Mix fixture', () {
    final project = tempDirPerTest('ritual_design_mix_');
    setUp(() => copyFixture('flutter_mix_app', project()));

    group('When its design-system catalog is read', () {
      late List<String> tokens;
      setUp(
        () => tokens = [
          for (final token in _catalog(project()).tokens) token.name,
        ],
      );

      test('Then its ColorToken and SpaceToken constants are the tokens', () {
        expect(tokens, ['brandPrimary', 'spaceMd']);
      });
    });
  });

  group('Given an app whose widgets live in lib/ui_kit/', () {
    final project = tempDirPerTest('ritual_design_folder_');
    setUp(() {
      writeFile(project(), 'pubspec.yaml', 'name: folder_app\n');
      writeFile(
        project(),
        'lib/ui_kit/pill.dart',
        'class Pill extends StatelessWidget {\n'
            '  Widget build(BuildContext context) => Chip(label: label);\n'
            '}\n',
      );
      writeFile(
        project(),
        'lib/screens/home.dart',
        'class Home extends StatelessWidget {}\n',
      );
    });

    group('When init proposes a design system', () {
      late DesignSystem? proposed;
      setUp(() {
        final opened = openProject(project());
        proposed = proposeDesignSystem(opened.profile, opened.index);
      });

      test('Then the ui_kit folder is the in-house component set', () {
        expect(proposed?.components, ['lib/ui_kit/**']);
      });
    });
  });
}

import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/review_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

typedef _GateOf = Gate Function(ProjectProfile profile, DesignCatalog? catalog);

Gate _reuse(ProjectProfile profile, DesignCatalog? catalog) =>
    ReuseGate(catalog);

Gate _style(ProjectProfile profile, DesignCatalog? catalog) =>
    StyleGate(profile, catalog);

/// Runs one gate on [root]'s working tree against its last commit, with the design system
/// `ritual init` proposes for the project switched on.
Future<GateResult> _run(Directory root, _GateOf gateOf) async {
  final project = openProject(root);
  final config = RitualConfig(
    ui: UiConfig(
      designSystem: proposeDesignSystem(project.profile, project.index),
    ),
  );
  final gate = gateOf(project.profile, DesignCatalog.of(config, project.index));
  final results = await runGatesAt(
    root,
    [gate],
    baseline: AnalyzerBaseline.empty,
    config: config,
  );
  return results.single;
}

String _widget(String name, String body) =>
    '''
import 'package:flutter/material.dart';

class $name extends StatelessWidget {
  const $name({super.key});

  @override
  Widget build(BuildContext context) => $body;
}
''';

void _append(Directory root, String path, String text) =>
    File('${root.path}/$path').writeAsStringSync(text, mode: FileMode.append);

const _pagePath = 'lib/features/profile/presentation/profile_screen_page.dart';

void main() {
  group('Given a committed copy of the Riverpod fixture', () {
    final project = tempDirPerTest('ritual_review_riverpod_');
    setUp(() async {
      copyFixture('flutter_riverpod_app', project());
      await commitAll(project());
    });

    group('When a widget named like ProfileScreen is added', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _pagePath,
          _widget('ProfileScreenPage', 'const Placeholder()'),
        );
        result = await _run(project(), _reuse);
      });

      test('Then G10 points the new widget at the existing ProfileScreen', () {
        expect(
          result.detail,
          contains(
            '- ProfileScreenPage ($_pagePath:3) is like: ProfileScreen '
            '(lib/features/profile/presentation/profile_screen.dart:',
          ),
        );
      });
    });

    group('When a widget with an unrelated name is added', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/features/profile/presentation/avatar_badge.dart',
          _widget('AvatarBadge', 'const Placeholder()'),
        );
        result = await _run(project(), _reuse);
      });

      test('Then G10 passes', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group(
      'When a file whose look-alike widget was already committed is edited',
      () {
        late GateResult result;
        setUp(() async {
          writeFile(
            project(),
            _pagePath,
            _widget('ProfileScreenPage', 'const Placeholder()'),
          );
          await commitAll(project());
          _append(project(), _pagePath, '// edited\n');
          result = await _run(project(), _reuse);
        });

        test('Then G10 passes: only new declarations are compared', () {
          expect(result.verdict, Verdict.pass, reason: result.detail);
        });
      },
    );

    group('When a widget with a hard-coded color is added', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _pagePath,
          _widget('ProfileScreenPage', 'Container(color: Color(0xFF123456))'),
        );
        result = await _run(project(), _style);
      });

      test('Then G11 reports a literal color with theme advice', () {
        expect(
          result.detail,
          contains(
            '$_pagePath:7 literal_color: '
            'literal Color: use Theme.of(context).colorScheme',
          ),
        );
      });
    });

    group('When a widget with a literal font size is added', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _pagePath,
          _widget(
            'ProfileScreenPage',
            "Text('x', style: TextStyle(fontSize: 18))",
          ),
        );
        result = await _run(project(), _style);
      });

      test('Then G11 reports the literal font size', () {
        expect(result.detail, contains('$_pagePath:7 literal_font_size'));
      });
    });

    group('When a line is added to a file whose old lines hold a color', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          _pagePath,
          _widget('ProfileScreenPage', 'Container(color: Colors.red)'),
        );
        await commitAll(project());
        _append(project(), _pagePath, '// edited\n');
        result = await _run(project(), _style);
      });

      test('Then G11 passes: only added lines are judged', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });
  });

  group('Given a committed copy of the in-house design-system fixture', () {
    final project = tempDirPerTest('ritual_review_ds_');
    setUp(() async {
      copyFixture('flutter_design_system_app', project());
      await commitAll(project());
    });

    group('When a screen uses a raw FilledButton', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/confirm_screen.dart',
          _widget(
            'ConfirmScreen',
            "FilledButton(onPressed: () {}, child: const Text('OK'))",
          ),
        );
        result = await _run(project(), _style);
      });

      test('Then G11 blocks and says to use AppButton instead', () {
        expect(result.verdict, Verdict.fail);
        expect(
          result.detail,
          contains('raw_widget: use AppButton instead of FilledButton'),
        );
      });
    });

    group('When a new widget rebuilds what AppButton wraps', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/confirm_button.dart',
          _widget(
            'ConfirmButton',
            "FilledButton(onPressed: () {}, child: const Text('OK'))",
          ),
        );
        result = await _run(project(), _reuse);
      });

      test('Then G10 offers the design-system component', () {
        expect(
          result.detail,
          contains(
            '- ConfirmButton (lib/confirm_button.dart:3) is like: '
            'AppButton (design system; already wraps FilledButton)',
          ),
        );
      });
    });
  });

  group('Given a committed copy of the Mix fixture', () {
    final project = tempDirPerTest('ritual_review_mix_');
    setUp(() async {
      copyFixture('flutter_mix_app', project());
      await commitAll(project());
    });

    group('When a Mix styler gets a literal color', () {
      late GateResult result;
      setUp(() async {
        writeFile(
          project(),
          'lib/widgets/alert_card.dart',
          _widget(
            'AlertCard',
            'Box(style: BoxStyler().color(Color(0xFFFF0000)))',
          ),
        );
        result = await _run(project(), _style);
      });

      test('Then G11 advises a Mix token', () {
        expect(
          result.detail,
          contains('literal Color: use a Mix token (brandPrimary())'),
        );
      });
    });

    group('When the token file itself gets a literal color', () {
      late GateResult result;
      setUp(() async {
        _append(
          project(),
          'lib/theme/tokens.dart',
          'const fallback = Color(0xFF000000);\n',
        );
        result = await _run(project(), _style);
      });

      test('Then G11 passes: design-system token files are exempt', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });
  });

  group('Given a committed copy of the pure Dart package fixture', () {
    final project = tempDirPerTest('ritual_review_dart_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      await commitAll(project());
    });

    group('When a file with a color literal is added', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/src/palette.dart', 'final red = Color(1);\n');
        result = await _run(project(), _style);
      });

      test('Then G11 skips: style rules are for Flutter UI', () {
        expect(result.verdict, Verdict.skip);
      });
    });
  });
}

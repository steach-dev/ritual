import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/review_gates.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

Future<GateResult> _runStyle(
  Directory root, {
  RitualConfig config = const RitualConfig(),
}) async => (await runGatesAt(
  root,
  [StyleGate(detect(root), null)],
  baseline: AnalyzerBaseline.empty,
  config: config,
)).single;

void main() {
  group('Given a committed copy of the Riverpod Flutter fixture', () {
    final project = tempDirPerTest('ritual_quality_flutter_');
    setUp(() async {
      copyFixture('flutter_riverpod_app', project());
      await commitAll(project());
    });

    group('When a State adds an undisposed TextEditingController', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/features/profile/presentation/form.dart', '''
import 'package:flutter/material.dart';

class NameForm extends StatefulWidget {
  const NameForm({super.key});
  @override
  State<NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<NameForm> {
  final _name = TextEditingController();

  @override
  Widget build(BuildContext context) => TextField(controller: _name);
}
''');
        result = await _runStyle(project());
      });

      test('Then G11 blocks with undisposed_controller under standard', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
        expect(result.detail, contains('undisposed_controller'));
      });
    });

    group('When a State disposes its TextEditingController in dispose()', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/features/profile/presentation/form.dart', '''
import 'package:flutter/material.dart';

class NameForm extends StatefulWidget {
  const NameForm({super.key});
  @override
  State<NameForm> createState() => _NameFormState();
}

class _NameFormState extends State<NameForm> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(controller: _name);
}
''');
        result = await _runStyle(project());
      });

      test('Then G11 passes cleanly', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });
    });

    group('When a widget instantiates ScrollController inside build()', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/features/profile/presentation/list.dart', '''
import 'package:flutter/material.dart';

class FeedList extends StatelessWidget {
  const FeedList({super.key});

  @override
  Widget build(BuildContext context) {
    final scroll = ScrollController();
    return ListView(controller: scroll);
  }
}
''');
        result = await _runStyle(project());
      });

      test('Then G11 blocks with controller_in_build', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
        expect(result.detail, contains('controller_in_build'));
      });
    });

    group('When a ConsumerWidget calls ref.watch inside onPressed', () {
      late GateResult result;
      setUp(() async {
        writeFile(project(), 'lib/features/profile/presentation/save.dart', '''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class SaveButton extends ConsumerWidget {
  const SaveButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ElevatedButton(
      onPressed: () {
        ref.watch(myProvider);
      },
      child: const Icon(Icons.save),
    );
  }
}
''');
        result = await _runStyle(project());
      });

      test('Then G11 blocks with riverpod_watch_in_callback', () {
        expect(result.verdict, Verdict.fail, reason: result.detail);
        expect(result.detail, contains('riverpod_watch_in_callback'));
      });
    });

    group(
      'When a widget uses Consumer(builder: (context, ref, _) => ref.watch)',
      () {
        late GateResult result;
        setUp(() async {
          writeFile(
            project(),
            'lib/features/profile/presentation/good.dart',
            '''
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class GoodBadge extends StatelessWidget {
  const GoodBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final value = ref.watch(myProvider);
        return Text('\$value');
      },
    );
  }
}
''',
          );
          result = await _runStyle(project());
        });

        test(
          'Then G11 does not false-positive on the Consumer builder ref',
          () {
            expect(result.verdict, Verdict.pass, reason: result.detail);
          },
        );
      },
    );

    group(
      'When a localized Flutter app adds hardcoded Text("Save profile")',
      () {
        late GateResult standardResult;
        late GateResult strictResult;
        setUp(() async {
          writeFile(project(), 'l10n.yaml', 'arb-dir: lib/l10n\n');
          writeFile(project(), 'lib/features/profile/presentation/cta.dart', '''
import 'package:flutter/material.dart';

class SaveCta extends StatelessWidget {
  const SaveCta({super.key});

  @override
  Widget build(BuildContext context) => const Text('Save profile');
}
''');
          standardResult = await _runStyle(project());
          strictResult = await _runStyle(
            project(),
            config: const RitualConfig(
              enforcement: EnforcementConfig(preset: EnforcementPreset.strict),
            ),
          );
        });

        test(
          'Then standard warns and strict blocks with hardcoded_string_l10n',
          () {
            expect(standardResult.verdict, Verdict.warn);
            expect(standardResult.detail, contains('hardcoded_string_l10n'));
            expect(strictResult.verdict, Verdict.fail);
          },
        );
      },
    );

    group('When a build() method exceeds ui.max_build_lines', () {
      late GateResult result;
      setUp(() async {
        final children = List.generate(
          20,
          (index) => '        const SizedBox(height: $index),',
        ).join('\n');
        writeFile(project(), 'lib/features/profile/presentation/huge.dart', '''
import 'package:flutter/material.dart';

class HugeView extends StatelessWidget {
  const HugeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
$children
      ],
    );
  }
}
''');
        result = await _runStyle(
          project(),
          config: const RitualConfig(ui: UiConfig(maxBuildLines: 10)),
        );
      });

      test('Then G11 reports oversized_build', () {
        expect(result.verdict, Verdict.warn);
        expect(result.detail, contains('oversized_build'));
      });
    });
  });

  group('Given a committed copy of dart_pkg', () {
    final project = tempDirPerTest('ritual_quality_dart_');
    setUp(() async {
      copyFixture('dart_pkg', project());
      await commitAll(project());
    });

    group('When a file adds an empty catch block', () {
      late GateResult standardResult;
      late GateResult relaxedResult;
      setUp(() async {
        writeFile(project(), 'lib/src/swallow.dart', '''
void safeRun(void Function() work) {
  try {
    work();
  } catch (_) {}
}
''');
        standardResult = await _runStyle(project());
        relaxedResult = await _runStyle(
          project(),
          config: const RitualConfig(
            enforcement: EnforcementConfig(preset: EnforcementPreset.relaxed),
          ),
        );
      });

      test('Then standard warns with empty_catch and relaxed disables it', () {
        expect(standardResult.verdict, Verdict.warn);
        expect(standardResult.detail, contains('empty_catch'));
        expect(relaxedResult.verdict, Verdict.skip);
      });
    });
  });
}

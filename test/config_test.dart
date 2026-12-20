import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_file.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:test/test.dart';

import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

/// Every field set to a non-default value, so a field dropped on write or read shows up.
const _customConfig = RitualConfig(
  codegenCommand: 'dart run build_runner build',
  generatedGlobs: ['**/*.g.dart'],
  frameworkOverrides: {FrameworkCategory.state: Framework.bloc},
  layers: [
    Layer(
      name: 'presentation',
      paths: ['lib/features/*/presentation/**'],
      mayImport: ['domain'],
    ),
    Layer(name: 'domain', paths: ['lib/features/*/domain/**']),
  ],
  rules: [
    CustomRule(
      id: 'no-navigator-push',
      paths: ['lib/**'],
      exclude: ['lib/core/routing/**'],
      forbidCall: ['Navigator.push'],
      message: 'Use GoRouter instead of Navigator.push.',
    ),
    CustomRule(
      id: 'no-http',
      paths: ['lib/features/*/presentation/**'],
      forbidImport: ['package:http/**'],
      message: 'Use repository clients instead of package:http.',
      severity: RuleSeverity.warn,
    ),
  ],
  ui: UiConfig(
    themeFiles: ['lib/core/theme/**'],
    maxBuildLines: 90,
    designSystem: DesignSystem(
      package: 'app_ui',
      components: ['packages/app_ui/lib/**'],
      tokens: ['packages/app_ui/lib/src/tokens/**'],
    ),
    surfaces: [Surface(width: 390, height: 844, textScale: 1.5)],
    guidelines: [SweepGuideline.tapTarget, SweepGuideline.labels],
    isolatePerFile: true,
    autoSweep: false,
    maxAutoSweepFiles: 3,
  ),
  requireTestsForNewPublicApi: false,
  enforcement: EnforcementConfig(
    preset: EnforcementPreset.strict,
    overrides: {EnforcedCheck.reuse: EnforcementLevel.warn},
  ),
  customGates: [
    CustomGateConfig(name: 'l10n', run: 'flutter gen-l10n'),
    CustomGateConfig(
      name: 'dcm',
      run: 'dcm analyze lib',
      blocking: false,
      timeoutSeconds: 60,
    ),
  ],
  budgets: Budgets(repairRounds: 2, runMinutes: 20, runUsd: 1.5),
  runner: RunnerConfig(model: 'claude-sonnet-5-5'),
);

void main() {
  for (final (label, config) in [
    ('the default config', const RitualConfig()),
    ('a config with every field customized', _customConfig),
  ]) {
    group('Given $label', () {
      group('When it is written as YAML and parsed back', () {
        late RitualConfig parsed;
        setUp(() => parsed = _loaded(parseConfig(configToYaml(config))));

        test('Then nothing is lost or changed', () {
          expect(parsed.toJson(), config.toJson());
        });
      });
    });
  }

  group('Given the default config', () {
    group('When it is rendered as YAML', () {
      late String yaml;
      setUp(() => yaml = configToYaml(const RitualConfig()));

      test('Then it equals test/goldens/ritual_default.yaml', () {
        expectGolden(yaml, 'test/goldens/ritual_default.yaml');
      });
    });
  });

  group('Given a ritual.yaml with only `version: 1`', () {
    group('When it is parsed', () {
      late RitualConfig parsed;
      setUp(() => parsed = _loaded(parseConfig('version: 1\n')));

      test('Then every section takes its default', () {
        expect(parsed.toJson(), const RitualConfig().toJson());
      });
    });
  });

  _rejects(
    'a misspelled top-level key `budget`',
    'version: 1\nbudget:\n  repair_rounds: 2\n',
    'budget: unknown key',
  );
  _rejects(
    'a non-numeric repair_rounds',
    'version: 1\nbudgets:\n  repair_rounds: four\n',
    'budgets.repair_rounds: expected a positive integer, got four',
  );
  _rejects(
    'a layer importing a layer that does not exist',
    'version: 1\nlayers:\n'
        '  - name: domain\n    paths: ["lib/domain/**"]\n'
        '  - name: data\n    paths: ["lib/data/**"]\n    may_import: [domian]\n',
    'layers[1].may_import[0]: unknown layer "domian"',
  );
  _rejects(
    'two layers with the same name',
    'version: 1\nlayers:\n'
        '  - name: core\n    paths: ["lib/core/**"]\n'
        '  - name: core\n    paths: ["lib/shared/**"]\n',
    'layers[1].name: duplicate layer "core"',
  );
  _rejects(
    'a routing framework given as the state override',
    'version: 1\nframeworks:\n  state: go_router\n',
    'frameworks.state: "go_router" is not a known state framework',
  );
  _rejects(
    'a surface without a height',
    'version: 1\nui:\n  sweep:\n    surfaces:\n      - width: 360\n',
    'ui.sweep.surfaces[0].height: required',
  );
  _rejects(
    'an unknown sweep guideline',
    'version: 1\nui:\n  sweep:\n    guidelines: [tap_target, bogus]\n',
    'ui.sweep.guidelines[1]: unknown guideline "bogus"',
  );
  _rejects(
    'an unknown enforce preset',
    'version: 1\nenforce:\n  preset: extreme\n',
    'enforce.preset: unknown preset "extreme"',
  );
  _rejects(
    'an unknown enforce level',
    'version: 1\nenforce:\n  style: deny\n',
    'enforce.style: unknown enforcement "deny"',
  );
  _rejects(
    'a custom rule missing both forbid_import and forbid_call',
    'version: 1\nrules:\n  - id: empty\n    paths: ["lib/**"]\n    message: "Oops"\n',
    'rules[0]: expected at least one of forbid_import or forbid_call',
  );
  _rejects(
    'duplicate custom rule ids',
    'version: 1\nrules:\n'
        '  - id: dup\n    paths: ["lib/**"]\n    forbid_call: ["print"]\n    message: "No print"\n'
        '  - id: dup\n    paths: ["lib/**"]\n    forbid_call: ["print"]\n    message: "No print"\n',
    'rules[1].id: duplicate rule "dup"',
  );
  _rejects(
    'duplicate custom gate names',
    'version: 1\ngates:\n  custom:\n'
        '    - name: check\n      run: "dart --version"\n'
        '    - name: check\n      run: "dart --version"\n',
    'gates.custom[1].name: duplicate custom gate "check"',
  );
  _rejects(
    'a custom gate with an empty command',
    'version: 1\ngates:\n  custom:\n    - name: empty\n      run: "   "\n',
    'gates.custom[0].run: command must not be empty',
  );
  _rejects('no version', 'layers: []\n', 'version: required');
  _rejects(
    'a future version 2',
    'version: 2\n',
    'version: unsupported version 2',
  );
  _rejects('malformed YAML', 'version: 1\nlayers: [\n', 'invalid YAML at line');

  group('Given a ritual.yaml with three independent mistakes', () {
    group('When it is parsed', () {
      late List<String> errors;
      setUp(
        () => errors = _errorsOf(
          'version: 1\nbudget: {}\nbudgets:\n  run_minutes: -5\nrunner:\n  kind: aider\n',
        ),
      );

      test('Then all three are reported, not just the first', () {
        expect(errors, hasLength(3), reason: errors.join('\n'));
      });
    });
  });

  group('Given a project without ritual.yaml', () {
    final project = tempDirPerTest('ritual_config_');
    group('When its config is loaded', () {
      late ConfigResult result;
      setUp(() => result = loadConfig(project()));

      test('Then the result is ConfigMissing', () {
        expect(result, isA<ConfigMissing>());
      });
    });
  });

  group('Given a project that already has a ritual.yaml', () {
    final project = tempDirPerTest('ritual_config_');
    late File existing;
    setUp(
      () =>
          existing = File('${project().path}/ritual.yaml')
            ..writeAsStringSync('version: 1\n# hand-written\n'),
    );

    group('When a config is written without overwrite', () {
      Object? thrown;
      setUp(() {
        thrown = null;
        try {
          writeConfig(project(), _customConfig);
        } on FileSystemException catch (error) {
          thrown = error;
        }
      });

      test('Then it refuses with a FileSystemException', () {
        expect(thrown, isA<FileSystemException>());
      });
      test('Then the existing file is left untouched', () {
        expect(existing.readAsStringSync(), 'version: 1\n# hand-written\n');
      });
    });

    group('When a config is written with overwrite', () {
      setUp(() => writeConfig(project(), _customConfig, overwrite: true));

      test('Then loading it returns the written config', () {
        expect(_loaded(loadConfig(project())).toJson(), _customConfig.toJson());
      });
    });
  });

  group(
    'Given the default config and one with 2 repair rounds and a layer',
    () {
      const changed = RitualConfig(
        budgets: Budgets(repairRounds: 2),
        layers: [
          Layer(name: 'core', paths: ['lib/core/**']),
        ],
      );
      group('When they are diffed', () {
        late List<String> changes;
        setUp(
          () => changes = [
            for (final change in diffConfigs(const RitualConfig(), changed))
              change.path,
          ],
        );

        test('Then exactly the changed paths are reported', () {
          expect(changes, unorderedEquals(['layers', 'budgets.repair_rounds']));
        });
      });
    },
  );

  group('Given two identical configs', () {
    group('When they are diffed', () {
      late List<ConfigChange> changes;
      setUp(() => changes = diffConfigs(_customConfig, _customConfig));

      test('Then no changes are reported', () {
        expect(changes, isEmpty);
      });
    });
  });
}

/// Given-When-Then for a ritual.yaml that must be rejected with an error containing [expected].
void _rejects(String given, String yaml, String expected) {
  group('Given a ritual.yaml with $given', () {
    group('When it is parsed', () {
      late List<String> errors;
      setUp(() => errors = _errorsOf(yaml));

      test('Then the error names the exact path and problem', () {
        expect(errors, contains(startsWith(expected)));
      });
    });
  });
}

RitualConfig _loaded(ConfigResult result) => switch (result) {
  ConfigLoaded(:final config) => config,
  final other => fail('expected ConfigLoaded, got:\n$other'),
};

List<String> _errorsOf(String yaml) => switch (parseConfig(yaml)) {
  ConfigInvalid(:final errors) => [for (final error in errors) '$error'],
  final other => fail('expected ConfigInvalid, got $other'),
};

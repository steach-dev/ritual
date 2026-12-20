import 'package:ritual_cli/src/config/custom_gate.dart';
import 'package:ritual_cli/src/config/custom_rule.dart';
import 'package:ritual_cli/src/config/enforcement.dart';
import 'package:ritual_cli/src/detect/detect.dart';

export 'package:ritual_cli/src/config/custom_gate.dart';
export 'package:ritual_cli/src/config/custom_rule.dart';
export 'package:ritual_cli/src/config/enforcement.dart';

/// Agent CLIs `ritual run` can drive; [id] is the ritual.yaml value, [executable] the program.
enum RunnerKind {
  claudeCode('claude_code', 'claude', 'Claude Code'),
  codex('codex', 'codex', 'Codex'),
  antigravity('antigravity', 'agy', 'Antigravity');

  const RunnerKind(this.id, this.executable, this.label);
  final String id;
  final String executable;
  final String label;
}

/// An architectural layer: files matching [paths] may import only the layers in [mayImport].
class Layer {
  const Layer({
    required this.name,
    required this.paths,
    this.mayImport = const [],
  });

  final String name;

  /// Path globs relative to the project root, e.g. `lib/features/*/domain/**`.
  final List<String> paths;
  final List<String> mayImport;

  Map<String, Object?> toJson() => {
    'name': name,
    'paths': paths,
    'may_import': mayImport,
  };
}

/// One screen configuration the UI sweep (G8) reruns widget tests on, in logical pixels.
class Surface {
  const Surface({
    required this.width,
    required this.height,
    this.textScale = 1.0,
  });

  final int width;
  final int height;
  final double textScale;

  Map<String, Object?> toJson() => {
    'width': width,
    'height': height,
    'text_scale': textScale,
  };
}

/// The design system agents must build UI with (ARCHITECTURE §3.12).
class DesignSystem {
  const DesignSystem({
    this.package,
    this.components = const [],
    this.tokens = const [],
  });

  /// The pub package that provides it (`mix`, `forui`, or an in-house package); null for an
  /// in-house folder inside the app.
  final String? package;

  /// Globs of the project's own component files (in-house widgets, wrappers around [package]).
  final List<String> components;

  /// Globs of the files that hold its tokens (colors, spacing, text styles).
  final List<String> tokens;

  Map<String, Object?> toJson() => {
    'package': package,
    'components': components,
    'tokens': tokens,
  };
}

/// Accessibility guidelines the UI sweep (G8) evaluates after each widget test.
enum SweepGuideline {
  tapTarget('tap_target', 'androidTapTargetGuideline'),
  labels('labels', 'labeledTapTargetGuideline'),
  contrast('contrast', 'textContrastGuideline');

  const SweepGuideline(this.id, this.symbol);

  final String id;

  /// The `flutter_test` constant name emitted into the sweep wrapper.
  final String symbol;

  static SweepGuideline? byId(String id) =>
      values.where((guideline) => guideline.id == id).firstOrNull;
}

class UiConfig {
  const UiConfig({
    this.themeFiles = const [],
    this.surfaces = defaultSurfaces,
    this.guidelines = SweepGuideline.values,
    this.isolatePerFile = false,
    this.autoSweep = true,
    this.maxAutoSweepFiles = defaultMaxAutoSweepFiles,
    this.maxBuildLines = defaultMaxBuildLines,
    this.designSystem,
  });

  static const defaultMaxAutoSweepFiles = 5;
  static const defaultMaxBuildLines = 120;

  /// Narrow phone, and the same with large text.
  static const phoneSurfaces = [
    Surface(width: 360, height: 640),
    Surface(width: 360, height: 640, textScale: 2),
  ];

  /// Phone surfaces plus desktop (spike S1); used unless the project only targets phones.
  static const defaultSurfaces = [
    ...phoneSurfaces,
    Surface(width: 1280, height: 800),
  ];

  /// Globs of files allowed to hold raw colors and text styles (style gate G11).
  final List<String> themeFiles;
  final List<Surface> surfaces;

  /// Accessibility guidelines evaluated by G8 (defaults to all three).
  final List<SweepGuideline> guidelines;

  /// When true, G8 runs each swept widget test file in its own `flutter test` invocation.
  final bool isolatePerFile;

  /// When true, G8 automatically sweeps changed/affected widget tests even without a contract.
  final bool autoSweep;

  /// Cap on widget test files auto-swept in one run without an explicit contract.
  final int maxAutoSweepFiles;

  /// Maximum lines allowed in a touched `build()` method before `oversized_build` fires.
  final int maxBuildLines;

  /// Null: plain Material/Cupertino, no project design system.
  final DesignSystem? designSystem;

  Map<String, Object?> toJson() => {
    'theme_files': themeFiles,
    if (maxBuildLines != defaultMaxBuildLines) 'max_build_lines': maxBuildLines,
    'design_system': ?designSystem?.toJson(),
    'sweep': {
      'surfaces': [for (final surface in surfaces) surface.toJson()],
      if (!_isDefaultGuidelines(guidelines))
        'guidelines': [for (final guideline in guidelines) guideline.id],
      if (isolatePerFile) 'isolate_per_file': true,
      if (!autoSweep) 'auto': false,
      if (maxAutoSweepFiles != defaultMaxAutoSweepFiles)
        'max_auto_files': maxAutoSweepFiles,
    },
  };
}

bool _isDefaultGuidelines(List<SweepGuideline> guidelines) {
  if (guidelines.length != SweepGuideline.values.length) return false;
  for (var index = 0; index < guidelines.length; index++) {
    if (guidelines[index] != SweepGuideline.values[index]) return false;
  }
  return true;
}

/// Limits for one `ritual run`; breaching any of them stops the run as `blocked`.
class Budgets {
  const Budgets({this.repairRounds = 4, this.runMinutes = 45, this.runUsd = 5});

  final int repairRounds;
  final int runMinutes;

  /// Spend cap across all stages; each stage gets a share via `--max-budget-usd` (spike S3).
  final double runUsd;

  Map<String, Object?> toJson() => {
    'repair_rounds': repairRounds,
    'run_minutes': runMinutes,
    'run_usd': runUsd,
  };
}

class RunnerConfig {
  const RunnerConfig({this.kind = RunnerKind.claudeCode, this.model});

  final RunnerKind kind;

  /// Model passed to the runner; null uses the runner's default.
  final String? model;

  Map<String, Object?> toJson() => {'kind': kind.id, 'model': model};
}

/// The project's `ritual.yaml`: human decisions only. Facts Ritual can detect (SDKs, frameworks,
/// codegen builders, project kind) come from [detect] on every run and are never stored here.
class RitualConfig {
  const RitualConfig({
    this.codegenCommand,
    this.generatedGlobs = defaultGeneratedGlobs,
    this.frameworkOverrides = const {},
    this.layers = const [],
    this.rules = const [],
    this.ui = const UiConfig(),
    this.requireTestsForNewPublicApi = true,
    this.enforcement = const EnforcementConfig(),
    this.customGates = const [],
    this.budgets = const Budgets(),
    this.runner = const RunnerConfig(),
  });

  static const version = 1;
  static const fileName = 'ritual.yaml';
  static const defaultGeneratedGlobs = [
    '**/*.g.dart',
    '**/*.freezed.dart',
    '**/*.gr.dart',
    '**/*.mocks.dart',
  ];

  /// Overrides the codegen command; null derives it from the profile (build_runner when detected).
  final String? codegenCommand;
  final List<String> generatedGlobs;

  /// Settles ambiguous detection, e.g. a project depending on both riverpod and bloc.
  final Map<FrameworkCategory, Framework> frameworkOverrides;
  final List<Layer> layers;
  final List<CustomRule> rules;
  final UiConfig ui;
  final bool requireTestsForNewPublicApi;
  final EnforcementConfig enforcement;
  final List<CustomGateConfig> customGates;
  final Budgets budgets;
  final RunnerConfig runner;

  Map<String, Object?> toJson() => {
    'version': version,
    'codegen': {'command': codegenCommand},
    'generated_globs': generatedGlobs,
    'frameworks': {
      for (final MapEntry(:key, :value) in frameworkOverrides.entries)
        key.name: value.id,
    },
    'layers': [for (final layer in layers) layer.toJson()],
    if (rules.isNotEmpty) 'rules': [for (final rule in rules) rule.toJson()],
    'ui': ui.toJson(),
    'tests': {'require_for_new_public_api': requireTestsForNewPublicApi},
    if (!enforcement.isDefault) 'enforce': enforcement.toJson(),
    if (customGates.isNotEmpty)
      'gates': {
        'custom': [for (final gate in customGates) gate.toJson()],
      },
    'budgets': budgets.toJson(),
    'runner': runner.toJson(),
  };
}

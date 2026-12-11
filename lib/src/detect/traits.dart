import 'dart:io';

import 'package:pub_semver/pub_semver.dart';

/// Platforms a Flutter project builds for, from its platform folders.
enum AppPlatform { android, ios, web, macos, windows, linux }

/// Project facts beyond kind and frameworks that change what Ritual must guard against.
/// Each names the agent failure it exists to prevent; the archetype research behind them
/// is in docs/research/.
enum ProjectTrait {
  addToApp(
    'add_to_app',
    prevents:
        "Assuming a standalone app entrypoint and breaking the host app's native build.",
  ),
  flutterFlowExport(
    'flutterflow_export',
    prevents: 'Editing FlutterFlow-owned code that the next export overwrites.',
    protectedGlobs: ['lib/flutter_flow/**'],
  ),
  publishable(
    'publishable',
    prevents:
        'Changing public API without a CHANGELOG entry and a semver-correct version bump.',
  ),
  officialMvvm(
    'official_mvvm',
    prevents:
        "Adding a third-party state library to an app on Flutter's recommended MVVM "
        '(ChangeNotifier view models, provider for dependency injection).',
  ),
  flameGame(
    'flame_game',
    prevents:
        'Driving per-frame game state through setState, or sweeping game canvases for overflow.',
  ),
  driftDatabase(
    'drift_database',
    prevents:
        'Changing a Drift table without a schema version bump and migration.',
  ),
  legacyDart2(
    'legacy_dart2',
    prevents:
        'Writing records, patterns or sealed classes in a package whose language version is below 3.0.',
  ),
  preNullSafety(
    'pre_null_safety',
    prevents:
        'Running agents on code that current Dart SDKs refuse to compile (language version below 2.12).',
  );

  const ProjectTrait(
    this.id, {
    required this.prevents,
    this.protectedGlobs = const [],
  });

  /// Stable snake_case identifier used in JSON and ritual.yaml.
  final String id;

  /// The failure this trait exists to prevent.
  final String prevents;

  /// Files agents must not edit when the trait is present (same treatment as generated files).
  final List<String> protectedGlobs;
}

/// Inputs to trait detection that the detector has already read.
typedef TraitInputs = ({
  Directory root,
  Map<String, String?> packages,
  bool isPackage,
  String? dartSdk,
  bool flutterModule,
  bool publishable,
});

final _nullSafety = Version(2, 12, 0);
final _dart3 = Version(3, 0, 0);

/// The traits present in a project, in declaration order.
List<ProjectTrait> detectTraits(TraitInputs inputs) {
  final language = _languageVersion(inputs.dartSdk);
  bool exists(String path) =>
      FileSystemEntity.typeSync('${inputs.root.path}/$path') !=
      FileSystemEntityType.notFound;
  return [
    for (final trait in ProjectTrait.values)
      if (switch (trait) {
        ProjectTrait.addToApp => inputs.flutterModule,
        ProjectTrait.flutterFlowExport => exists(
          'lib/flutter_flow/flutter_flow_theme.dart',
        ),
        ProjectTrait.publishable => inputs.isPackage && inputs.publishable,
        ProjectTrait.officialMvvm =>
          inputs.packages.containsKey('provider') &&
              exists('lib/ui') &&
              exists('lib/data/repositories'),
        ProjectTrait.flameGame => inputs.packages.containsKey('flame'),
        ProjectTrait.driftDatabase => inputs.packages.containsKey('drift'),
        ProjectTrait.legacyDart2 =>
          language != null && language >= _nullSafety && language < _dart3,
        ProjectTrait.preNullSafety =>
          language != null && language < _nullSafety,
      })
        trait,
  ];
}

/// Platform folders present at [root] (only meaningful for Flutter projects).
List<AppPlatform> detectPlatforms(Directory root) => [
  for (final platform in AppPlatform.values)
    if (Directory('${root.path}/${platform.name}').existsSync()) platform,
];

/// The language version a package gets is the lower bound of its `environment: sdk:`.
Version? _languageVersion(String? constraint) {
  if (constraint == null) return null;
  try {
    return switch (VersionConstraint.parse(constraint)) {
      VersionRange(:final min?) => min,
      _ => null,
    };
  } on FormatException {
    return null;
  }
}

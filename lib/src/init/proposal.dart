import 'package:glob/glob.dart';
import 'package:path/path.dart' as pathlib;

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/design/design_system.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:ritual_cli/src/layers/layer_check.dart';

/// The feature-first clean-architecture layers init recognises, with the imports each may make.
enum CleanLayer {
  presentation('lib/features/*/presentation/**', ['domain', 'core']),
  domain('lib/features/*/domain/**', ['core']),
  data('lib/features/*/data/**', ['domain', 'core']),
  core('lib/core/**', []);

  const CleanLayer(this.glob, this.mayImport);

  final String glob;
  final List<String> mayImport;
}

/// Platforms that need the wide (desktop) sweep surface.
const _widePlatforms = {
  AppPlatform.web,
  AppPlatform.macos,
  AppPlatform.windows,
  AppPlatform.linux,
};

final _themeFileName = RegExp(
  r'(^|_)(theme|themes|colors|palette)(_|\.)',
  caseSensitive: false,
);

/// What the user decides in `ritual init`'s question batch.
typedef InitAnswers = ({
  bool enforceLayers,
  bool requireTests,
  Framework? stateFramework,
  bool useDesignSystem,
});

/// Everything `ritual init` derives from the project before asking anything.
class InitProposal {
  const InitProposal({
    required this.layers,
    required this.violations,
    required this.stateCandidates,
    required this.surfaces,
    required this.generatedGlobs,
    required this.designSystem,
    this.themeFiles = const [],
  });

  /// Layer rules inferred from the folder layout; empty when no known layout is found.
  final List<Layer> layers;

  /// Imports in the current code that already break [layers].
  final List<LayerViolation> violations;

  /// State libraries the project depends on; more than one means init asks which to use.
  final List<Framework> stateCandidates;
  final List<Surface> surfaces;
  final List<String> generatedGlobs;

  /// The design system found in the project, if any (ARCHITECTURE §3.12).
  final DesignSystem? designSystem;

  /// Theme file globs detected in Flutter projects for G11 style exemptions.
  final List<String> themeFiles;

  RitualConfig toConfig(InitAnswers answers) => RitualConfig(
    generatedGlobs: generatedGlobs,
    frameworkOverrides: {FrameworkCategory.state: ?answers.stateFramework},
    layers: answers.enforceLayers ? layers : const [],
    ui: UiConfig(
      themeFiles: themeFiles,
      surfaces: surfaces,
      designSystem: answers.useDesignSystem ? designSystem : null,
    ),
    requireTestsForNewPublicApi: answers.requireTests,
  );
}

/// Derives init's proposal from the detected [profile] and the project [index].
InitProposal propose(ProjectProfile profile, ProjectIndex index) {
  final layers = _inferLayers(index);
  final designSystem = proposeDesignSystem(profile, index);
  final generatedGlobs = {
    ...RitualConfig.defaultGeneratedGlobs,
    if (profile.usesDartFrog) ...['.dart_frog/**', 'build/**'],
    if (profile.usesServerpod) 'lib/src/generated/**',
    for (final trait in profile.traits) ...trait.protectedGlobs,
  }.toList();
  return InitProposal(
    layers: layers,
    violations: LayerMap(layers).violations(index),
    stateCandidates: [
      for (final framework in Framework.values)
        if (framework.category == FrameworkCategory.state &&
            framework.packages.any(profile.packages.containsKey))
          framework,
    ],
    surfaces:
        profile.usesFlutter &&
            profile.platforms.isNotEmpty &&
            !profile.platforms.any(_widePlatforms.contains)
        ? UiConfig.phoneSurfaces
        : UiConfig.defaultSurfaces,
    generatedGlobs: generatedGlobs,
    designSystem: designSystem,
    themeFiles: _inferThemeFiles(
      profile,
      index,
      designSystem,
      generatedGlobs: generatedGlobs,
    ),
  );
}

/// Infers `ui.theme_files` globs for Flutter projects so G11 does not flag theme definitions.
List<String> _inferThemeFiles(
  ProjectProfile profile,
  ProjectIndex index,
  DesignSystem? designSystem, {
  required List<String> generatedGlobs,
}) {
  if (!profile.usesFlutter) return const [];
  final covered = [
    for (final glob in [...?designSystem?.tokens, ...generatedGlobs])
      Glob(glob),
  ];
  final folderGlobs = <String>{};
  final singleFiles = <String>{};
  for (final path in index.files.keys) {
    if (!path.startsWith('lib/') || covered.any((glob) => glob.matches(path))) {
      continue;
    }
    final segments = pathlib.posix.split(path);
    final themeIndex = segments.indexWhere(
      (segment) => segment == 'theme' || segment == 'themes',
    );
    if (themeIndex > 0 && themeIndex < segments.length - 1) {
      folderGlobs.add('${segments.take(themeIndex + 1).join('/')}/**');
    } else if (_themeFileName.hasMatch(segments.last)) {
      singleFiles.add(path);
    }
  }
  final folders = [for (final glob in folderGlobs) Glob(glob)];
  return [
    ...folderGlobs,
    for (final file in singleFiles)
      if (!folders.any((glob) => glob.matches(file))) file,
  ]..sort();
}

/// Clean layers that hold at least one project file; `may_import` only names layers present.
List<Layer> _inferLayers(ProjectIndex index) {
  final present = [
    for (final layer in CleanLayer.values)
      if (index.files.keys.any(Glob(layer.glob).matches)) layer,
  ];
  if (!present.any((layer) => layer != CleanLayer.core)) return const [];
  final names = {for (final layer in present) layer.name};
  return [
    for (final layer in present)
      Layer(
        name: layer.name,
        paths: [layer.glob],
        mayImport: layer.mayImport.where(names.contains).toList(),
      ),
  ];
}

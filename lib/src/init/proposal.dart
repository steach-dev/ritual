import 'package:glob/glob.dart';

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

  RitualConfig toConfig(InitAnswers answers) => RitualConfig(
    generatedGlobs: generatedGlobs,
    frameworkOverrides: {FrameworkCategory.state: ?answers.stateFramework},
    layers: answers.enforceLayers ? layers : const [],
    ui: UiConfig(
      surfaces: surfaces,
      designSystem: answers.useDesignSystem ? designSystem : null,
    ),
    requireTestsForNewPublicApi: answers.requireTests,
  );
}

/// Derives init's proposal from the detected [profile] and the project [index].
InitProposal propose(ProjectProfile profile, ProjectIndex index) {
  final layers = _inferLayers(index);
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
    generatedGlobs: {
      ...RitualConfig.defaultGeneratedGlobs,
      if (profile.usesDartFrog) ...['.dart_frog/**', 'build/**'],
      if (profile.usesServerpod) 'lib/src/generated/**',
      for (final trait in profile.traits) ...trait.protectedGlobs,
    }.toList(),
    designSystem: proposeDesignSystem(profile, index),
  );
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

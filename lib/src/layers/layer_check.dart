import 'package:glob/glob.dart';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/index/project_index.dart';

/// An import from a file in one layer into a layer it may not depend on.
class LayerViolation {
  const LayerViolation({
    required this.file,
    required this.layer,
    required this.imported,
    required this.importedLayer,
  });

  final String file;
  final String layer;
  final String imported;
  final String importedLayer;

  @override
  String toString() => '$layer → $importedLayer: $file imports $imported';
}

/// Maps project files to the layers whose path globs match them (first match wins).
class LayerMap {
  LayerMap(this.layers)
    : _globs = [
        for (final layer in layers)
          (layer: layer, globs: [for (final path in layer.paths) Glob(path)]),
      ];

  final List<Layer> layers;
  final List<({Layer layer, List<Glob> globs})> _globs;

  Layer? layerOf(String path) => _globs
      .where((entry) => entry.globs.any((glob) => glob.matches(path)))
      .firstOrNull
      ?.layer;

  /// Every dependency in [index] that crosses into a layer its source layer may not import.
  List<LayerViolation> violations(ProjectIndex index) => [
    for (final file in index.files.values)
      if (layerOf(file.path) case final from?)
        for (final dependency in file.dependencies)
          if (layerOf(dependency) case final to?
              when to.name != from.name && !from.mayImport.contains(to.name))
            LayerViolation(
              file: file.path,
              layer: from.name,
              imported: dependency,
              importedLayer: to.name,
            ),
  ];
}

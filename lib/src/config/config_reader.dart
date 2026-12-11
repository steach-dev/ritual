import 'package:ritual/src/config/config.dart';
import 'package:ritual/src/detect/detect.dart';
import 'package:yaml/yaml.dart';

/// A problem in ritual.yaml at a [path] such as `layers[1].may_import[0]`.
class ConfigError {
  const ConfigError(this.path, this.message);

  final String path;
  final String message;

  @override
  String toString() => path.isEmpty ? message : '$path: $message';
}

sealed class ConfigResult {
  const ConfigResult();
}

final class ConfigLoaded extends ConfigResult {
  const ConfigLoaded(this.config);
  final RitualConfig config;
}

/// Every problem found, not just the first, so one edit can fix them all.
final class ConfigInvalid extends ConfigResult {
  const ConfigInvalid(this.errors);
  final List<ConfigError> errors;

  @override
  String toString() => errors.join('\n');
}

final class ConfigMissing extends ConfigResult {
  const ConfigMissing();
}

/// Parses and validates ritual.yaml [text]. Optional sections fall back to [RitualConfig] defaults.
ConfigResult parseConfig(String text) {
  final Object? root;
  try {
    root = loadYaml(text);
  } on YamlException catch (error) {
    final line = error.span?.start.line;
    return ConfigInvalid([
      ConfigError(
        '',
        'invalid YAML${line == null ? '' : ' at line ${line + 1}'}: ${error.message}',
      ),
    ]);
  }
  final errors = <ConfigError>[];
  final config = _readConfig(_Node(root, '', errors));
  return errors.isEmpty ? ConfigLoaded(config) : ConfigInvalid(errors);
}

/// A YAML value plus where it sits in the document; reports problems against that path.
class _Node {
  _Node(this.value, this.path, this.errors);

  final Object? value;
  final String path;
  final List<ConfigError> errors;

  bool get isMissing => value == null;

  void fail(String message) => errors.add(ConfigError(path, message));

  _Node operator [](String key) => _Node(
    switch (value) {
      final Map<Object?, Object?> map => map[key],
      _ => null,
    },
    path.isEmpty ? key : '$path.$key',
    errors,
  );

  /// True when this node is a mapping; reports a non-mapping and every key outside [allowed].
  bool isMappingOf(Set<String> allowed) {
    final node = value;
    if (node == null) return false;
    if (node is! Map<Object?, Object?>) {
      fail('expected a mapping');
      return false;
    }
    for (final key in node.keys.where((key) => !allowed.contains(key))) {
      this['$key'].fail('unknown key (expected one of: ${allowed.join(', ')})');
    }
    return true;
  }

  List<_Node> items() => switch (value) {
    null => const [],
    final List<Object?> list => [
      for (var index = 0; index < list.length; index++)
        _Node(list[index], '$path[$index]', errors),
    ],
    _ => _failed('expected a list', const []),
  };

  String? string({bool required = false}) => switch (value) {
    null => required ? _failed('required', null) : null,
    final String text => text,
    _ => _failed('expected a string', null),
  };

  List<String> strings() => [for (final item in items()) ?item.string()];

  int? positiveInt({bool required = false}) => switch (value) {
    null => required ? _failed('required', null) : null,
    final int number when number > 0 => number,
    final other => _failed('expected a positive integer, got $other', null),
  };

  double? positiveNumber() => switch (value) {
    null => null,
    final num number when number > 0 => number.toDouble(),
    final other => _failed('expected a positive number, got $other', null),
  };

  bool? boolean() => switch (value) {
    null => null,
    final bool flag => flag,
    final other => _failed('expected true or false, got $other', null),
  };

  T _failed<T>(String message, T fallback) {
    fail(message);
    return fallback;
  }
}

const _topLevelKeys = {
  'version',
  'codegen',
  'generated_globs',
  'frameworks',
  'layers',
  'ui',
  'tests',
  'budgets',
  'runner',
};

RitualConfig _readConfig(_Node root) {
  if (root.isMissing) {
    root.fail(
      'empty file; expected at least `version: ${RitualConfig.version}`',
    );
    return const RitualConfig();
  }
  if (!root.isMappingOf(_topLevelKeys)) return const RitualConfig();
  _checkVersion(root['version']);
  final globs = root['generated_globs'];
  final tests = root['tests'];
  return RitualConfig(
    codegenCommand: root['codegen'].isMappingOf(const {'command'})
        ? root['codegen']['command'].string()
        : null,
    generatedGlobs: globs.isMissing
        ? RitualConfig.defaultGeneratedGlobs
        : globs.strings(),
    frameworkOverrides: _readFrameworks(root['frameworks']),
    layers: _readLayers(root['layers']),
    ui: _readUi(root['ui']),
    requireTestsForNewPublicApi:
        (tests.isMappingOf(const {'require_for_new_public_api'})
            ? tests['require_for_new_public_api'].boolean()
            : null) ??
        true,
    budgets: _readBudgets(root['budgets']),
    runner: _readRunner(root['runner']),
  );
}

void _checkVersion(_Node node) {
  if (node.isMissing) {
    node.fail('required (current version: ${RitualConfig.version})');
  } else if (node.value != RitualConfig.version) {
    node.fail(
      'unsupported version ${node.value}; this Ritual reads version ${RitualConfig.version}',
    );
  }
}

Map<FrameworkCategory, Framework> _readFrameworks(_Node node) {
  final categories = {
    for (final category in FrameworkCategory.values) category.name: category,
  };
  if (!node.isMappingOf(categories.keys.toSet())) return const {};
  final overrides = <FrameworkCategory, Framework>{};
  for (final MapEntry(key: name, value: category) in categories.entries) {
    final entry = node[name];
    final id = entry.string();
    if (id == null) continue;
    final candidates = Framework.values.where(
      (framework) => framework.category == category,
    );
    final match = candidates.where((framework) => framework.id == id);
    if (match.isEmpty) {
      entry.fail(
        '"$id" is not a known $name framework (one of: ${candidates.map((framework) => framework.id).join(', ')})',
      );
    } else {
      overrides[category] = match.first;
    }
  }
  return overrides;
}

List<Layer> _readLayers(_Node node) {
  final read = <(_Node, Layer)>[];
  for (final item in node.items()) {
    if (_readLayer(item, read.map((entry) => entry.$2.name).toSet())
        case final layer?) {
      read.add((item, layer));
    }
  }
  final names = {for (final (_, layer) in read) layer.name};
  for (final (item, _) in read) {
    for (final imported in item['may_import'].items()) {
      if (imported.value case final String name when !names.contains(name)) {
        imported.fail('unknown layer "$name" (layers: ${names.join(', ')})');
      }
    }
  }
  return [for (final (_, layer) in read) layer];
}

Layer? _readLayer(_Node item, Set<String> earlierNames) {
  if (!item.isMappingOf(const {'name', 'paths', 'may_import'})) {
    if (item.isMissing) item.fail('expected a layer mapping');
    return null;
  }
  final name = item['name'].string(required: true);
  if (name == null) return null;
  if (earlierNames.contains(name)) {
    item['name'].fail('duplicate layer "$name"');
    return null;
  }
  final paths = item['paths'].strings();
  if (paths.isEmpty) item['paths'].fail('at least one path glob is required');
  return Layer(
    name: name,
    paths: paths,
    mayImport: item['may_import'].strings(),
  );
}

UiConfig _readUi(_Node node) {
  if (!node.isMappingOf(const {'theme_files', 'design_system', 'sweep'})) {
    return const UiConfig();
  }
  final sweep = node['sweep'];
  final surfaces = sweep.isMappingOf(const {'surfaces'})
      ? sweep['surfaces']
      : null;
  final design = node['design_system'];
  return UiConfig(
    themeFiles: node['theme_files'].strings(),
    designSystem: design.isMappingOf(const {'package', 'components', 'tokens'})
        ? DesignSystem(
            package: design['package'].string(),
            components: design['components'].strings(),
            tokens: design['tokens'].strings(),
          )
        : null,
    surfaces: surfaces == null || surfaces.isMissing
        ? UiConfig.defaultSurfaces
        : [for (final item in surfaces.items()) ?_readSurface(item)],
  );
}

Surface? _readSurface(_Node item) {
  if (!item.isMappingOf(const {'width', 'height', 'text_scale'})) {
    if (item.isMissing) item.fail('expected a surface mapping');
    return null;
  }
  final width = item['width'].positiveInt(required: true);
  final height = item['height'].positiveInt(required: true);
  final textScale = item['text_scale'].positiveNumber() ?? 1.0;
  if (width == null || height == null) return null;
  return Surface(width: width, height: height, textScale: textScale);
}

Budgets _readBudgets(_Node node) {
  const defaults = Budgets();
  if (!node.isMappingOf(const {'repair_rounds', 'run_minutes', 'run_usd'})) {
    return defaults;
  }
  return Budgets(
    repairRounds: node['repair_rounds'].positiveInt() ?? defaults.repairRounds,
    runMinutes: node['run_minutes'].positiveInt() ?? defaults.runMinutes,
    runUsd: node['run_usd'].positiveNumber() ?? defaults.runUsd,
  );
}

RunnerConfig _readRunner(_Node node) {
  if (!node.isMappingOf(const {'kind', 'model'})) return const RunnerConfig();
  final kindNode = node['kind'];
  final kindId = kindNode.string();
  final kind = kindId == null
      ? RunnerKind.claudeCode
      : RunnerKind.values.where((kind) => kind.id == kindId).firstOrNull;
  if (kind == null) {
    kindNode.fail(
      'unknown runner "$kindId" (supported: ${RunnerKind.values.map((kind) => kind.id).join(', ')})',
    );
  }
  return RunnerConfig(
    kind: kind ?? RunnerKind.claudeCode,
    model: node['model'].string(),
  );
}

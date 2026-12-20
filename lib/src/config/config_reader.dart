import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';
import 'package:yaml/yaml.dart';

/// A problem in ritual.yaml at a [path] such as `layers[1].may_import[0]`.
typedef ConfigError = PathError;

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
  final config = _readConfig(CheckedNode(root, '', errors));
  return errors.isEmpty ? ConfigLoaded(config) : ConfigInvalid(errors);
}

const _topLevelKeys = {
  'version',
  'codegen',
  'generated_globs',
  'frameworks',
  'layers',
  'rules',
  'ui',
  'tests',
  'enforce',
  'gates',
  'budgets',
  'runner',
};

RitualConfig _readConfig(CheckedNode root) {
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
    rules: _readRules(root['rules']),
    ui: _readUi(root['ui']),
    requireTestsForNewPublicApi:
        (tests.isMappingOf(const {'require_for_new_public_api'})
            ? tests['require_for_new_public_api'].boolean()
            : null) ??
        true,
    enforcement: _readEnforcement(root['enforce']),
    customGates: _readCustomGates(root['gates']),
    budgets: _readBudgets(root['budgets']),
    runner: _readRunner(root['runner']),
  );
}

void _checkVersion(CheckedNode node) {
  if (node.isMissing) {
    node.fail('required (current version: ${RitualConfig.version})');
  } else if (node.value != RitualConfig.version) {
    node.fail(
      'unsupported version ${node.value}; this Ritual reads version ${RitualConfig.version}',
    );
  }
}

Map<FrameworkCategory, Framework> _readFrameworks(CheckedNode node) {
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

List<Layer> _readLayers(CheckedNode node) {
  final read = <(CheckedNode, Layer)>[];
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

Layer? _readLayer(CheckedNode item, Set<String> earlierNames) {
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

List<CustomRule> _readRules(CheckedNode node) {
  final rules = <CustomRule>[];
  final seen = <String>{};
  for (final item in node.items()) {
    if (_readRule(item, seen) case final rule?) {
      seen.add(rule.id);
      rules.add(rule);
    }
  }
  return rules;
}

CustomRule? _readRule(CheckedNode item, Set<String> earlierIds) {
  if (!item.isMappingOf(const {
    'id',
    'paths',
    'exclude',
    'forbid_import',
    'forbid_call',
    'message',
    'severity',
  })) {
    if (item.isMissing) item.fail('expected a rule mapping');
    return null;
  }
  final id = item['id'].string(required: true);
  final paths = item['paths'].strings();
  final message = item['message'].string(required: true);
  final forbidImport = item['forbid_import'].strings();
  final forbidCall = item['forbid_call'].strings();
  final severityId = item['severity'].string();
  final severity = severityId == null
      ? RuleSeverity.error
      : RuleSeverity.byId(severityId);
  if (id != null && earlierIds.contains(id)) {
    item['id'].fail('duplicate rule "$id"');
  }
  if (paths.isEmpty) item['paths'].fail('at least one path glob is required');
  if (forbidImport.isEmpty && forbidCall.isEmpty) {
    item.fail('expected at least one of forbid_import or forbid_call');
  }
  if (severity == null) {
    item['severity'].fail(
      'unknown severity "$severityId" (supported: error, warn)',
    );
  }
  if (id == null || message == null) return null;
  return CustomRule(
    id: id,
    paths: paths,
    exclude: item['exclude'].strings(),
    forbidImport: forbidImport,
    forbidCall: forbidCall,
    message: message,
    severity: severity ?? RuleSeverity.error,
  );
}

UiConfig _readUi(CheckedNode node) {
  if (!node.isMappingOf(const {
    'theme_files',
    'max_build_lines',
    'design_system',
    'sweep',
  })) {
    return const UiConfig();
  }
  final sweep = node['sweep'];
  final hasSweep = sweep.isMappingOf(const {
    'surfaces',
    'guidelines',
    'isolate_per_file',
    'auto',
    'max_auto_files',
  });
  final surfaces = hasSweep ? sweep['surfaces'] : null;
  final design = node['design_system'];
  return UiConfig(
    themeFiles: node['theme_files'].strings(),
    maxBuildLines:
        node['max_build_lines'].positiveInt() ?? UiConfig.defaultMaxBuildLines,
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
    guidelines: hasSweep
        ? _readSweepGuidelines(sweep['guidelines'])
        : SweepGuideline.values,
    isolatePerFile: hasSweep
        ? (sweep['isolate_per_file'].boolean() ?? false)
        : false,
    autoSweep: hasSweep ? (sweep['auto'].boolean() ?? true) : true,
    maxAutoSweepFiles: hasSweep
        ? (sweep['max_auto_files'].positiveInt() ??
              UiConfig.defaultMaxAutoSweepFiles)
        : UiConfig.defaultMaxAutoSweepFiles,
  );
}

List<SweepGuideline> _readSweepGuidelines(CheckedNode node) {
  if (node.isMissing) return SweepGuideline.values;
  final parsed = <SweepGuideline>[];
  for (final item in node.items()) {
    final id = item.string(required: true);
    if (id == null) continue;
    final match = SweepGuideline.byId(id);
    if (match == null) {
      item.fail(
        'unknown guideline "$id" (supported: '
        '${SweepGuideline.values.map((guideline) => guideline.id).join(', ')})',
      );
    } else if (!parsed.contains(match)) {
      parsed.add(match);
    }
  }
  return parsed;
}

Surface? _readSurface(CheckedNode item) {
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

EnforcementConfig _readEnforcement(CheckedNode node) {
  final keys = {'preset', for (final check in EnforcedCheck.values) check.id};
  if (!node.isMappingOf(keys)) return const EnforcementConfig();
  final presetNode = node['preset'];
  final presetId = presetNode.string();
  final preset = presetId == null
      ? EnforcementPreset.standard
      : EnforcementPreset.byId(presetId);
  if (preset == null) {
    presetNode.fail(
      'unknown preset "$presetId" (supported: '
      '${EnforcementPreset.values.map((item) => item.id).join(', ')})',
    );
  }
  final overrides = <EnforcedCheck, EnforcementLevel>{};
  for (final check in EnforcedCheck.values) {
    final entry = node[check.id];
    final levelId = entry.string();
    if (levelId == null) continue;
    final level = EnforcementLevel.byId(levelId);
    if (level == null) {
      entry.fail(
        'unknown enforcement "$levelId" (supported: '
        '${EnforcementLevel.values.map((item) => item.id).join(', ')})',
      );
    } else {
      overrides[check] = level;
    }
  }
  return EnforcementConfig(
    preset: preset ?? EnforcementPreset.standard,
    overrides: overrides,
  );
}

List<CustomGateConfig> _readCustomGates(CheckedNode node) {
  if (!node.isMappingOf(const {'custom'})) return const [];
  final gates = <CustomGateConfig>[];
  final seen = <String>{};
  for (final item in node['custom'].items()) {
    if (_readCustomGate(item, seen) case final gate?) {
      seen.add(gate.name);
      gates.add(gate);
    }
  }
  return gates;
}

CustomGateConfig? _readCustomGate(CheckedNode item, Set<String> earlierNames) {
  if (!item.isMappingOf(const {'name', 'run', 'blocking', 'timeout_seconds'})) {
    if (item.isMissing) item.fail('expected a custom gate mapping');
    return null;
  }
  final name = item['name'].string(required: true);
  final run = item['run'].string(required: true);
  if (name != null && earlierNames.contains(name)) {
    item['name'].fail('duplicate custom gate "$name"');
  }
  if (run != null && run.trim().isEmpty) {
    item['run'].fail('command must not be empty');
  }
  final blocking = item['blocking'].boolean() ?? true;
  final timeout =
      item['timeout_seconds'].positiveInt() ??
      CustomGateConfig.defaultTimeoutSeconds;
  if (name == null || run == null || run.trim().isEmpty) return null;
  return CustomGateConfig(
    name: name,
    run: run,
    blocking: blocking,
    timeoutSeconds: timeout,
  );
}

Budgets _readBudgets(CheckedNode node) {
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

RunnerConfig _readRunner(CheckedNode node) {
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

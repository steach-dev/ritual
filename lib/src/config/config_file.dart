import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';

/// Reads `<root>/ritual.yaml`: [ConfigMissing] when absent, else the parse result.
ConfigResult loadConfig(Directory root) {
  final file = File('${root.path}/${RitualConfig.fileName}');
  return file.existsSync()
      ? parseConfig(file.readAsStringSync())
      : const ConfigMissing();
}

/// Writes `<root>/ritual.yaml`. Refuses to replace an existing file unless [overwrite]:
/// callers show [diffConfigs] and get confirmation first (PRD FR-4).
void writeConfig(
  Directory root,
  RitualConfig config, {
  bool overwrite = false,
}) {
  final file = File('${root.path}/${RitualConfig.fileName}');
  if (file.existsSync() && !overwrite) {
    throw FileSystemException(
      '${RitualConfig.fileName} already exists; review the diff and confirm before overwriting',
      file.path,
    );
  }
  file.writeAsStringSync(configToYaml(config));
}

/// Renders [config] as YAML: block style, stable key order, strings double-quoted
/// (so globs like `**/*.g.dart` never need YAML escaping rules).
String configToYaml(RitualConfig config) {
  final out = StringBuffer(
    '# Ritual harness config: decisions only. Detected facts (SDKs, frameworks,\n'
    '# codegen builders) are re-read from the project on every run.\n',
  );
  writeBlockYaml(out, config.toJson());
  return out.toString();
}

/// One difference between two configs at a [path] such as `budgets.repair_rounds`.
class ConfigChange {
  const ConfigChange(this.path, this.before, this.after);

  final String path;
  final Object? before;
  final Object? after;

  @override
  String toString() => '$path: ${jsonEncode(before)} → ${jsonEncode(after)}';
}

/// Field-level differences from [before] to [after]; empty when they are equivalent.
List<ConfigChange> diffConfigs(RitualConfig before, RitualConfig after) =>
    _diff(before.toJson(), after.toJson(), '');

List<ConfigChange> _diff(Object? before, Object? after, String path) {
  if (before is Map<String, Object?> && after is Map<String, Object?>) {
    return [
      for (final key in {...before.keys, ...after.keys})
        ..._diff(before[key], after[key], path.isEmpty ? key : '$path.$key'),
    ];
  }
  if (before is List<Object?> &&
      after is List<Object?> &&
      before.length == after.length) {
    return [
      for (var index = 0; index < before.length; index++)
        ..._diff(before[index], after[index], '$path[$index]'),
    ];
  }
  return jsonEncode(before) == jsonEncode(after)
      ? const []
      : [ConfigChange(path, before, after)];
}

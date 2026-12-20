import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:pub_semver/pub_semver.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/skills/bundled_skills.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';
import 'package:yaml/yaml.dart';

/// When a skill loads: one or more dependencies (optionally within a version range), Flutter
/// or pure-Dart projects only, or always when unset.
class AppliesWhen {
  const AppliesWhen({
    this.dependencies = const [],
    this.version,
    this.flutter,
    this.framework,
  });

  final List<String> dependencies;
  final VersionConstraint? version;

  /// True = Flutter projects only; false = non-Flutter Dart only; null = both.
  final bool? flutter;

  /// Optional framework this skill belongs to, filtered by `ritual.yaml` framework overrides.
  final Framework? framework;

  bool matches(
    ProjectProfile profile, {
    Map<FrameworkCategory, Framework> frameworkOverrides = const {},
  }) {
    if (flutter != null && profile.usesFlutter != flutter) return false;
    final framework = this.framework;
    if (framework != null) {
      final chosen = frameworkOverrides[framework.category];
      if (chosen != null && chosen != framework) return false;
    }
    if (dependencies.isEmpty) return true;
    return dependencies.any((dep) => _matchesDependency(profile, dep));
  }

  bool _matchesDependency(ProjectProfile profile, String dependency) {
    if (!profile.packages.containsKey(dependency)) return false;
    final version = this.version;
    if (version == null) return true;
    final resolved = profile.packages[dependency];
    // Without pubspec.lock (packages, fresh clones), treat declared dependency as matching.
    if (resolved == null) return true;
    try {
      return version.allows(Version.parse(resolved));
    } on FormatException {
      return false;
    }
  }
}

/// Judgment code can't check, loaded into the stages or interactive sessions that need it.
class Skill {
  const Skill({
    required this.name,
    required this.appliesWhen,
    required this.stages,
    required this.prevents,
    required this.maxTokens,
    required this.body,
  });

  final String name;
  final AppliesWhen appliesWhen;
  final List<Stage> stages;

  /// The failure the skill exists to prevent; a skill without one doesn't ship.
  final String prevents;
  final int maxTokens;

  /// The guidance itself (Markdown after the front matter).
  final String body;
}

final _frontMatter = RegExp(r'^---\n([\s\S]*?)\n---\n?([\s\S]*)$');

/// Parses a skill file: YAML front matter between `---` lines, then the body. Every problem is
/// reported at its path; a body longer than `max_tokens` is one of them.
({Skill? skill, List<PathError> errors}) parseSkill(String text) {
  final match = _frontMatter.firstMatch(text.replaceAll('\r\n', '\n'));
  if (match == null) {
    return (skill: null, errors: [const PathError('', 'no front matter')]);
  }
  final errors = <PathError>[];
  final Object? yaml;
  try {
    yaml = loadYaml(match.group(1)!);
  } on YamlException catch (error) {
    return (skill: null, errors: [PathError('', error.message)]);
  }
  final node = CheckedNode(yaml, '', errors)
    ..isMappingOf(const {
      'name', 'applies_when', 'stages', 'prevents', 'max_tokens', //
    });
  final body = match.group(2)!.trim();
  final maxTokens = node['max_tokens'].positiveInt(required: true);
  if (maxTokens != null && estimateTokens(body) > maxTokens) {
    errors.add(
      PathError(
        'body',
        '~${estimateTokens(body)} tokens, over max_tokens $maxTokens',
      ),
    );
  }
  final skill = Skill(
    name: node['name'].string(required: true) ?? '',
    appliesWhen: _appliesWhen(node['applies_when']),
    stages: [
      for (final item in node['stages'].items())
        ?item.choice(Stage.values, required: true),
    ],
    prevents: _prevents(node['prevents']),
    maxTokens: maxTokens ?? 0,
    body: body,
  );
  if (skill.stages.isEmpty && !node['stages'].isMissing) {
    node['stages'].fail('at least one stage');
  }
  return (skill: errors.isEmpty ? skill : null, errors: errors);
}

String _prevents(CheckedNode node) {
  final text = node.string(required: true)?.trim() ?? '';
  if (text.isEmpty && !node.isMissing) {
    node.fail('name the failure this prevents');
  }
  return text;
}

AppliesWhen _appliesWhen(CheckedNode node) {
  if (!node.isMappingOf(const {
    'dependency',
    'dependencies',
    'version',
    'flutter',
    'framework',
  })) {
    return const AppliesWhen();
  }
  final single = node['dependency'].string();
  final multiple = [
    for (final item in node['dependencies'].items())
      ?item.string(required: true),
  ];
  final range = node['version'].string();
  VersionConstraint? version;
  if (range != null) {
    try {
      version = VersionConstraint.parse(range);
    } on FormatException catch (error) {
      node['version'].fail(error.message);
    }
  }
  return AppliesWhen(
    dependencies: [?single, ...multiple],
    version: version,
    flutter: node['flutter'].boolean(),
    framework: _frameworkById(node['framework']),
  );
}

Framework? _frameworkById(CheckedNode node) {
  final id = node.string();
  if (id == null) return null;
  final found = Framework.values
      .where((framework) => framework.id == id)
      .firstOrNull;
  if (found == null) node.fail('unknown framework "$id"');
  return found;
}

/// Where a project keeps its own skills, relative to the project root.
const projectSkillsPath = '.ritual/skills';

/// Every `*.md` skill in [dir] by name, with the problems of each file that doesn't parse.
({Map<String, Skill> skills, List<String> errors}) loadSkills(Directory dir) {
  final skills = <String, Skill>{};
  final errors = <String>[];
  if (!dir.existsSync()) return (skills: skills, errors: errors);
  final files =
      dir
          .listSync()
          .whereType<File>()
          .where((file) => file.path.endsWith('.md'))
          .toList()
        ..sort((left, right) => left.path.compareTo(right.path));
  for (final file in files) {
    final (:skill, errors: problems) = parseSkill(file.readAsStringSync());
    if (skill == null) {
      errors.addAll([
        for (final problem in problems)
          '${pathlib.basename(file.path)}: $problem',
      ]);
    } else {
      skills[skill.name] = skill;
    }
  }
  return (skills: skills, errors: errors);
}

/// Loads every skill embedded in Ritual (`lib/skills/*.md`), AOT-safe with zero package-URI lookup.
({Map<String, Skill> skills, List<String> errors}) loadBundledSkills() {
  final skills = <String, Skill>{};
  final errors = <String>[];
  for (final MapEntry(key: fileName, value: text)
      in bundledSkillFiles.entries) {
    final (:skill, errors: problems) = parseSkill(text);
    if (skill == null) {
      errors.addAll([for (final problem in problems) '$fileName: $problem']);
    } else {
      skills[skill.name] = skill;
    }
  }
  return (skills: skills, errors: errors);
}

/// The skills for [stage] (or all matching skills when [stage] is null) in a project with
/// [profile]: shipped ones, replaced by a project override with the same name
/// (`.ritual/skills/*.md`), plus the project's own; sorted by name.
List<Skill> selectSkills(
  ProjectProfile profile,
  Stage? stage, {
  required Map<String, Skill> shipped,
  Map<String, Skill> project = const {},
  Map<FrameworkCategory, Framework> frameworkOverrides = const {},
}) {
  final matched = [
    for (final skill in {...shipped, ...project}.values)
      if ((stage == null || skill.stages.contains(stage)) &&
          skill.appliesWhen.matches(
            profile,
            frameworkOverrides: frameworkOverrides,
          ))
        skill,
  ]..sort((left, right) => left.name.compareTo(right.name));
  // Without pubspec.lock, both riverpod-2 and riverpod-3 match; prefer the newer major.
  final hasRiverpod3 = matched.any((skill) => skill.name == 'riverpod-3');
  if (hasRiverpod3) {
    matched.removeWhere((skill) => skill.name == 'riverpod-2');
  }
  return matched;
}

/// Loads and selects every skill that applies to [project] (bundled + `.ritual/skills/`).
Future<List<Skill>> skillsForProject(
  OpenProject project, {
  Stage? stage,
}) async {
  final shipped = loadBundledSkills().skills;
  final projectSkills = loadSkills(
    Directory(pathlib.join(project.root.path, projectSkillsPath)),
  ).skills;
  return selectSkills(
    project.profile,
    stage,
    shipped: shipped,
    project: projectSkills,
    frameworkOverrides: project.config.frameworkOverrides,
  );
}

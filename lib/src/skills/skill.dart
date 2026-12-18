import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as pathlib;
import 'package:pub_semver/pub_semver.dart';
import 'package:ritual_cli/src/context/context_pack.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/runner/runner.dart';
import 'package:ritual_cli/src/yaml/yaml_doc.dart';
import 'package:yaml/yaml.dart';

/// When a skill loads: a resolved dependency (optionally within a version range), Flutter
/// projects only, or always when both are absent.
class AppliesWhen {
  const AppliesWhen({this.dependency, this.version, this.flutter = false});

  final String? dependency;
  final VersionConstraint? version;
  final bool flutter;

  bool matches(ProjectProfile profile) {
    if (flutter && !profile.usesFlutter) return false;
    final dependency = this.dependency;
    if (dependency == null) return true;
    final resolved = profile.packages[dependency];
    if (resolved == null) return false;
    final version = this.version;
    if (version == null) return true;
    try {
      return version.allows(Version.parse(resolved));
    } on FormatException {
      return false;
    }
  }
}

/// Judgment code can't check, loaded into the stages that need it (ARCHITECTURE §6).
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
  if (!node.isMappingOf(const {'dependency', 'version', 'flutter'})) {
    return const AppliesWhen();
  }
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
    dependency: node['dependency'].string(),
    version: version,
    flutter: node['flutter'].boolean() ?? false,
  );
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

/// The skills shipped with Ritual (`lib/skills/`).
///
/// shortcut: resolves through the package config, so it works under `dart run` and
/// `pub global activate`, not in an AOT-compiled binary; embed the files when Ritual ships one.
Future<Directory> shippedSkillsDir() async {
  final uri = await Isolate.resolvePackageUri(
    Uri.parse('package:ritual_cli/skills/'),
  );
  return Directory.fromUri(uri!);
}

/// The skills for [stage] in a project with [profile]: shipped ones, replaced by a project
/// override with the same name (`.ritual/skills/*.md`), plus the project's own; sorted by name.
List<Skill> selectSkills(
  ProjectProfile profile,
  Stage stage, {
  required Map<String, Skill> shipped,
  Map<String, Skill> project = const {},
}) => [
  for (final skill in {...shipped, ...project}.values)
    if (skill.stages.contains(stage) && skill.appliesWhen.matches(profile))
      skill,
]..sort((left, right) => left.name.compareTo(right.name));

import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/doctor/external_tool.dart';
import 'package:ritual_cli/src/skills/skill.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// A project checked against the toolchain that would build it.
class DoctorReport {
  DoctorReport({
    required this.profile,
    required this.toolchain,
    required this.dartVersion,
    required this.flutterVersion,
    required this.problems,
    required this.tools,
  });

  final ProjectProfile profile;
  final Toolchain toolchain;
  final String? dartVersion;

  /// Null for pure Dart projects: Flutter is not queried for them.
  final String? flutterVersion;

  /// SDK constraint violations from pubspec `environment:` and pubspec.lock `sdks:`, projects
  /// Ritual can't work on, and project skills that don't parse.
  final List<String> problems;

  /// The tools this project needs, and the configured agent CLI, each with whether it was found.
  final Map<ExternalTool, bool> tools;

  bool get healthy => problems.isEmpty;

  /// Human-readable summary for `ritual doctor`.
  String toText() {
    final sdkParts = [
      'Dart ${dartVersion ?? 'not found'}',
      if (profile.usesFlutter) 'Flutter ${flutterVersion ?? 'not found'}',
    ];
    final toolSummary = [
      for (final MapEntry(:key, :value) in tools.entries)
        '${key.executable} (${value ? 'ok' : 'missing'})',
    ].join(', ');
    final frameworks = [
      for (final MapEntry(:key, :value) in profile.frameworks.entries)
        '${key.name}: ${value.id}',
    ].join(', ');
    return [
      'Project:    ${profile.name} (${profile.kind.id})',
      if (frameworks.isNotEmpty) 'Frameworks: $frameworks',
      if (profile.workspace.isNotEmpty)
        'Workspace:  ${profile.workspace.length} package(s)',
      'Toolchain:  ${sdkParts.join(', ')} (via ${toolchain.source.name}'
          '${toolchain.fvmVersion == null ? '' : ' ${toolchain.fvmVersion}'})',
      'Tools:      $toolSummary',
      if (healthy)
        'Status:     healthy'
      else ...[
        'Problems (${problems.length}):',
        for (final problem in problems) '  - $problem',
      ],
    ].join('\n');
  }

  Map<String, Object?> toJson() => {
    'profile': profile.toJson(),
    'toolchain': {
      'via': toolchain.source.name,
      'fvm': toolchain.fvmVersion,
      'dart': dartVersion,
      'flutter': flutterVersion,
      'problems': problems,
    },
    'tools': {
      for (final MapEntry(:key, :value) in tools.entries) key.executable: value,
    },
  };
}

/// Detects the project at [root] and checks [toolchain] against its SDK constraints.
/// Throws [FileSystemException] if there is no pubspec.yaml.
Future<DoctorReport> diagnose(
  Directory root,
  Toolchain toolchain, {
  bool Function(String executable) hasTool = isOnPath,
  RunnerKind runner = RunnerKind.claudeCode,
}) async {
  final profile = detect(root);
  const agentTools = {
    ExternalTool.claude,
    ExternalTool.agy,
    ExternalTool.codex,
  };
  final tools = {
    for (final tool in ExternalTool.values)
      if (tool.executable == runner.executable ||
          agentTools.contains(tool) ||
          tool.requiredBy(profile, root))
        tool: hasTool(tool.executable),
  };
  final dartVersion = await toolchain.dartVersion(root);
  final flutterVersion = profile.usesFlutter
      ? await toolchain.flutterVersion(root)
      : null;
  return DoctorReport(
    profile: profile,
    toolchain: toolchain,
    dartVersion: dartVersion,
    flutterVersion: flutterVersion,
    tools: tools,
    problems: [
      for (final MapEntry(:key, value: found) in tools.entries)
        if (!found && key.requiredBy(profile, root))
          '${key.executable} is not on PATH',
      ...sdkProblems('Dart', dartVersion, [
        profile.environment.dart,
        profile.lockSdks.dart,
      ]),
      if (profile.usesFlutter)
        ...sdkProblems('Flutter', flutterVersion, [
          profile.environment.flutter,
          profile.lockSdks.flutter,
        ]),
      if (profile.traits.contains(ProjectTrait.preNullSafety))
        'Language version below 2.12 (pre-null-safety): current Dart SDKs '
            'cannot compile it. Migrate with `dart migrate` on Dart 2.19, then retry.',
      for (final error in loadSkills(
        Directory('${root.path}/$projectSkillsPath'),
      ).errors)
        '$projectSkillsPath/$error (skill not loaded)',
    ],
  );
}

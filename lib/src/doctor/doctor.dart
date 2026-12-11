import 'dart:io';

import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/toolchain/toolchain.dart';

/// A project checked against the toolchain that would build it.
class DoctorReport {
  DoctorReport({
    required this.profile,
    required this.toolchain,
    required this.dartVersion,
    required this.flutterVersion,
    required this.problems,
  });

  final ProjectProfile profile;
  final Toolchain toolchain;
  final String? dartVersion;

  /// Null for pure Dart projects: Flutter is not queried for them.
  final String? flutterVersion;

  /// SDK constraint violations from pubspec `environment:` and pubspec.lock `sdks:`, and
  /// projects Ritual can't work on.
  final List<String> problems;

  bool get healthy => problems.isEmpty;

  Map<String, Object?> toJson() => {
    'profile': profile.toJson(),
    'toolchain': {
      'via': toolchain.source.name,
      'fvm': toolchain.fvmVersion,
      'dart': dartVersion,
      'flutter': flutterVersion,
      'problems': problems,
    },
  };
}

/// Detects the project at [root] and checks [toolchain] against its SDK constraints.
/// Throws [FileSystemException] if there is no pubspec.yaml.
Future<DoctorReport> diagnose(Directory root, Toolchain toolchain) async {
  final profile = detect(root);
  final dartVersion = await toolchain.dartVersion(root);
  final flutterVersion = profile.usesFlutter
      ? await toolchain.flutterVersion(root)
      : null;
  return DoctorReport(
    profile: profile,
    toolchain: toolchain,
    dartVersion: dartVersion,
    flutterVersion: flutterVersion,
    problems: [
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
    ],
  );
}

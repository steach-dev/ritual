import 'dart:convert';
import 'dart:io';

import 'package:pub_semver/pub_semver.dart';

/// Where a project's `dart` / `flutter` commands come from; [Enum.name] is the JSON value.
enum ToolchainSource {
  fvm(['fvm']),
  path([]);

  const ToolchainSource(this.commandPrefix);

  /// Words placed before `dart` / `flutter` when running a command.
  final List<String> commandPrefix;
}

/// Which `dart` / `flutter` commands a project uses: FVM-pinned or whatever is on PATH.
class Toolchain {
  Toolchain({this.fvmVersion});

  /// Flutter version pinned by FVM, or null when the project doesn't use FVM.
  final String? fvmVersion;

  ToolchainSource get source =>
      fvmVersion == null ? ToolchainSource.path : ToolchainSource.fvm;
  List<String> get dart => [...source.commandPrefix, 'dart'];
  List<String> get flutter => [...source.commandPrefix, 'flutter'];

  /// Looks for `.fvmrc` (FVM 3) or `.fvm/fvm_config.json` (FVM 2) in [root] and its parents,
  /// the same way FVM itself does, so workspace members inherit the repo-level pin.
  static Toolchain resolve(Directory root) {
    for (Directory? dir = root.absolute; dir != null; dir = _parentOf(dir)) {
      final fvmrc = File('${dir.path}/.fvmrc');
      if (fvmrc.existsSync()) {
        return Toolchain(fvmVersion: _readJson(fvmrc)['flutter'] as String?);
      }
      final legacy = File('${dir.path}/.fvm/fvm_config.json');
      if (legacy.existsSync()) {
        return Toolchain(
          fvmVersion: _readJson(legacy)['flutterSdkVersion'] as String?,
        );
      }
    }
    return Toolchain();
  }

  /// Runs `dart --version` through this toolchain; null if it can't be run or parsed.
  Future<String?> dartVersion(Directory root) async {
    final output = await _stdout(dart, ['--version'], root);
    return RegExp(r'Dart SDK version: (\S+)')
        .firstMatch(output ?? '')
        ?.group(1);
  }

  /// The FVM pin when there is one (running `fvm flutter` can trigger an SDK download),
  /// else the framework version reported by `flutter --version --machine`.
  Future<String?> flutterVersion(Directory root) async {
    if (fvmVersion != null) return fvmVersion;
    final output = await _stdout(flutter, ['--version', '--machine'], root);
    final start = output?.indexOf('{') ?? -1;
    if (start < 0) return null;
    try {
      final info = jsonDecode(output!.substring(start)) as Map<String, Object?>;
      return info['frameworkVersion'] as String?;
    } on FormatException {
      return null;
    }
  }
}

/// Why [version] of [sdk] fails any of [constraints] (pubspec and lockfile; nulls skipped).
/// Empty when every constraint is satisfied or there are none.
List<String> sdkProblems(
  String sdk,
  String? version,
  Iterable<String?> constraints,
) {
  final wanted = constraints.nonNulls.toList();
  if (wanted.isEmpty) return const [];
  if (version == null) return ['could not determine the $sdk version'];
  final Version actual;
  try {
    actual = Version.parse(version);
  } on FormatException {
    return ['$sdk version "$version" is not semver; cannot check $wanted'];
  }
  return [
    for (final constraint in wanted)
      if (!VersionConstraint.parse(constraint).allows(actual))
        '$sdk $version does not satisfy $constraint',
  ];
}

Future<String?> _stdout(
  List<String> command,
  List<String> args,
  Directory root,
) async {
  try {
    final result = await Process.run(command.first, [
      ...command.skip(1),
      ...args,
    ], workingDirectory: root.path);
    return result.exitCode == 0 ? result.stdout as String : null;
  } on ProcessException {
    return null;
  }
}

Directory? _parentOf(Directory dir) {
  final parent = dir.parent;
  return parent.path == dir.path ? null : parent;
}

Map<String, Object?> _readJson(File file) =>
    jsonDecode(file.readAsStringSync()) as Map<String, Object?>;

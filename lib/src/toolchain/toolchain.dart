import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:pub_semver/pub_semver.dart';

const _flutterChannels = {'stable', 'beta', 'dev', 'master', 'main'};

/// Where a project's `dart` / `flutter` commands come from; [Enum.name] is the JSON value.
enum ToolchainSource {
  fvm(['fvm']),
  path([]);

  const ToolchainSource(this.commandPrefix);

  /// Words placed before `dart` / `flutter` when running a command.
  final List<String> commandPrefix;
}

/// Whether [executable] needs `runInShell: true` on Windows (e.g. `.bat`/`.cmd` shims such as
/// `flutter`, `fvm`, `dart_frog`, `claude`). Native `.exe` tools (`dart`, `git`) do not.
bool needsShell(String executable) =>
    Platform.isWindows &&
    executable != 'git' &&
    executable != 'dart' &&
    !executable.toLowerCase().endsWith('.exe');

/// Current user's home directory from `HOME` (Unix) or `USERPROFILE` (Windows).
String? userHomePath([Map<String, String>? environment]) {
  final env = environment ?? Platform.environment;
  for (final key in const ['HOME', 'USERPROFILE']) {
    final value = env[key];
    if (value != null && value.isNotEmpty) return value;
  }
  return null;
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

  /// Looks for `.fvmrc` (FVM 3) or `.fvm/fvm_config.json` (FVM 2) in [root] and its ancestors
  /// up to the git repository root, never walking into `$HOME` so a global `~/.fvmrc` does not
  /// hijack unrelated projects.
  static Toolchain resolve(Directory root, {String? homePath}) {
    final home = _normalize(homePath ?? userHomePath());
    final start = _normalize(root.absolute.path);
    for (Directory? dir = root.absolute; dir != null; dir = _parentOf(dir)) {
      final current = _normalize(dir.path);
      if (home != null && current == home && start != home) break;
      final pin = _readFvmPin(dir);
      if (pin != null) return Toolchain(fvmVersion: pin);
      if (_isGitRoot(dir)) break;
    }
    return Toolchain();
  }

  /// Runs `dart --version` through this toolchain; null if it can't be run or parsed.
  Future<String?> dartVersion(Directory root) async {
    final output = await _stdout(dart, ['--version'], root);
    return RegExp(
      r'Dart SDK version: (\S+)',
    ).firstMatch(output ?? '')?.group(1);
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
/// Empty when every constraint is satisfied, there are none, or [version] is a channel pin.
List<String> sdkProblems(
  String sdk,
  String? version,
  Iterable<String?> constraints,
) {
  final wanted = constraints.nonNulls.toList();
  if (wanted.isEmpty) return const [];
  if (version == null) return ['could not determine the $sdk version'];
  if (_flutterChannels.contains(version.toLowerCase())) return const [];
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

String? _readFvmPin(Directory dir) {
  final fvmrc = File(pathlib.join(dir.path, '.fvmrc'));
  if (fvmrc.existsSync()) {
    final value = _readJson(fvmrc)?['flutter'];
    return value is String && value.isNotEmpty ? value : null;
  }
  final legacy = File(pathlib.join(dir.path, '.fvm', 'fvm_config.json'));
  if (legacy.existsSync()) {
    final value = _readJson(legacy)?['flutterSdkVersion'];
    return value is String && value.isNotEmpty ? value : null;
  }
  return null;
}

bool _isGitRoot(Directory dir) =>
    FileSystemEntity.typeSync(pathlib.join(dir.path, '.git')) !=
    FileSystemEntityType.notFound;

String? _normalize(String? path) =>
    path == null || path.isEmpty ? null : pathlib.normalize(path);

Future<String?> _stdout(
  List<String> command,
  List<String> args,
  Directory root,
) async {
  try {
    final result = await Process.run(
      command.first,
      [...command.skip(1), ...args],
      workingDirectory: root.path,
      runInShell: needsShell(command.first),
    );
    return result.exitCode == 0 ? result.stdout as String : null;
  } on ProcessException {
    return null;
  }
}

Directory? _parentOf(Directory dir) {
  final parent = dir.parent;
  return parent.path == dir.path ? null : parent;
}

Map<String, Object?>? _readJson(File file) {
  try {
    final decoded = jsonDecode(file.readAsStringSync());
    return decoded is Map<String, Object?> ? decoded : null;
  } on FormatException {
    return null;
  } on FileSystemException {
    return null;
  }
}

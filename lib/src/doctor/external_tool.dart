import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/compose.dart';

/// The programs Ritual starts, besides the project's own Dart and Flutter.
enum ExternalTool {
  git('git'),
  claude('claude'),
  codex('codex'),
  agy('agy'),
  dartFrog('dart_frog'),
  serverpod('serverpod'),
  docker('docker');

  const ExternalTool(this.executable);

  final String executable;

  /// Whether `ritual verify` cannot work on this project without it. An agent CLI is only
  /// needed for autonomous runs, so its absence is reported but is never a problem.
  bool requiredBy(ProjectProfile profile, Directory root) => switch (this) {
    git => true,
    claude || codex || agy => false,
    dartFrog => profile.usesDartFrog,
    serverpod => profile.usesServerpod,
    docker => profile.usesServerpod && hasComposeFile(root),
  };
}

/// Resolves the first matching file for [executable] on `PATH`, or null if not found.
String? findOnPath(String executable) {
  final folders = (Platform.environment['PATH'] ?? '').split(
    Platform.isWindows ? ';' : ':',
  );
  final suffixes = Platform.isWindows ? ['.exe', '.bat', '.cmd'] : [''];
  for (final folder in folders) {
    if (folder.isEmpty) continue;
    for (final suffix in suffixes) {
      final candidate = File(pathlib.join(folder, '$executable$suffix'));
      if (candidate.existsSync()) return candidate.path;
    }
  }
  return null;
}

/// Whether [executable] is a file in one of the folders on `PATH`.
bool isOnPath(String executable) => findOnPath(executable) != null;

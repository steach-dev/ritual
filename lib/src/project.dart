import 'dart:io';

import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/config/config_file.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/index/project_index.dart';

/// The project's own agent instruction files, in order of preference.
const agentDocs = ['AGENTS.md', 'CLAUDE.md', 'GEMINI.md'];

const _noInputExitCode = 66; // EX_NOINPUT
const _configExitCode = 78; // EX_CONFIG

/// Why a project can't be opened, with the exit code to report it under.
class ProjectUnavailable implements Exception {
  const ProjectUnavailable(this.message, this.exitCode);

  final String message;
  final int exitCode;
}

/// A project as every command sees it: detected facts, decisions, and a fresh index.
typedef OpenProject = ({
  Directory root,
  ProjectProfile profile,
  RitualConfig config,
  FileParser parser,
  ProjectIndex index,
});

/// Detects [root], reads its config (defaults when absent, or [configOverride] when given),
/// and updates and saves its index when files changed. Throws [ProjectUnavailable] without a
/// pubspec or with an invalid ritual.yaml.
OpenProject openProject(Directory root, {RitualConfig? configOverride}) {
  final RitualConfig config;
  if (configOverride != null) {
    config = configOverride;
  } else {
    switch (loadConfig(root)) {
      case ConfigLoaded(config: final loaded):
        config = loaded;
      case ConfigMissing():
        config = const RitualConfig();
      case ConfigInvalid(:final errors):
        throw ProjectUnavailable(
          '${RitualConfig.fileName} is invalid:\n${errors.join('\n')}',
          _configExitCode,
        );
    }
  }
  final ProjectProfile profile;
  try {
    profile = detect(root);
  } on FileSystemException catch (error) {
    throw ProjectUnavailable(
      '${error.message}: ${error.path}',
      _noInputExitCode,
    );
  }
  final parser = FileParser(
    packageName: profile.name,
    generatedGlobs: config.generatedGlobs,
    localPackages: profile.localPackages,
  );
  final previous = ProjectIndex.load(root);
  final index = ProjectIndex.build(root, parser, previous: previous);
  if (previous == null ||
      index.reparsed > 0 ||
      index.files.length != previous.files.length) {
    index.save(root);
  }
  return (
    root: root,
    profile: profile,
    config: config,
    parser: parser,
    index: index,
  );
}

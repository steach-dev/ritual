import 'dart:io';

import 'package:args/command_runner.dart';

import '../config/config.dart';
import '../config/config_file.dart';
import '../config/config_reader.dart';
import '../detect/detect.dart';
import '../index/file_parser.dart';
import '../index/index_model.dart';
import '../index/project_index.dart';

const _noInputExitCode = 66; // EX_NOINPUT
const _configExitCode = 78; // EX_CONFIG

/// Why the index of a project can't be built, with the exit code to report it under.
class IndexUnavailable implements Exception {
  const IndexUnavailable(this.message, this.exitCode);

  final String message;
  final int exitCode;
}

/// Updates the saved index of [root] (re-parsing only changed files), saves it and returns it.
ProjectIndex refreshIndex(Directory root) {
  final List<String> generatedGlobs;
  switch (loadConfig(root)) {
    case ConfigLoaded(:final config):
      generatedGlobs = config.generatedGlobs;
    case ConfigMissing():
      generatedGlobs = RitualConfig.defaultGeneratedGlobs;
    case ConfigInvalid(:final errors):
      throw IndexUnavailable(
        '${RitualConfig.fileName} is invalid:\n${errors.join('\n')}',
        _configExitCode,
      );
  }
  final String packageName;
  try {
    packageName = detect(root).name;
  } on FileSystemException catch (error) {
    throw IndexUnavailable('${error.message}: ${error.path}', _noInputExitCode);
  }
  final parser = FileParser(
    packageName: packageName,
    generatedGlobs: generatedGlobs,
  );
  return ProjectIndex.build(root, parser, previous: ProjectIndex.load(root))
    ..save(root);
}

abstract class _IndexedCommand extends Command<int> {
  _IndexedCommand(StringSink? out, StringSink? err)
    : out = out ?? stdout,
      err = err ?? stderr;

  final StringSink out;
  final StringSink err;

  Directory get root;

  /// Runs once the index is fresh.
  int report(ProjectIndex index);

  @override
  int run() {
    try {
      return report(refreshIndex(root));
    } on IndexUnavailable catch (error) {
      err.writeln(error.message);
      return error.exitCode;
    }
  }
}

/// `ritual index [project-dir]`: builds or updates `.ritual/index.json`.
class IndexCommand extends _IndexedCommand {
  IndexCommand({StringSink? out, StringSink? err}) : super(out, err);

  @override
  final name = 'index';
  @override
  final description = 'Build or update the project symbol index.';
  @override
  String get invocation => 'ritual index [project-dir]';

  @override
  Directory get root => Directory(argResults!.rest.firstOrNull ?? '.');

  @override
  int report(ProjectIndex index) {
    out.writeln(
      'Indexed ${index.files.length} files (${index.reparsed} parsed), '
      '${index.symbols.length} symbols → ${ProjectIndex.cachePath}',
    );
    return 0;
  }
}

/// `ritual find <query>`: searches the index by name, or by meaning with `--similar`.
class FindCommand extends _IndexedCommand {
  FindCommand({StringSink? out, StringSink? err}) : super(out, err) {
    argParser
      ..addOption(
        'kind',
        allowed: [for (final kind in SymbolKind.values) kind.id],
        help: 'Only symbols of this kind.',
      )
      ..addFlag(
        'similar',
        negatable: false,
        help:
            'Match names with the same words (AppPrimaryButton ~ ButtonPrimary).',
      )
      ..addOption('project', defaultsTo: '.', help: 'Project directory.');
  }

  @override
  final name = 'find';
  @override
  final description = 'Search the symbol index.';
  @override
  String get invocation => 'ritual find <query> [--kind <kind>] [--similar]';

  @override
  Directory get root => Directory(argResults!.option('project')!);

  @override
  int run() {
    if (argResults!.rest.length != 1) usageException('Give exactly one query.');
    return super.run();
  }

  @override
  int report(ProjectIndex index) {
    final query = argResults!.rest.single;
    final kind = SymbolKind.byId(argResults!.option('kind') ?? '');
    final matches = argResults!.flag('similar')
        ? index.similar(query, kind: kind)
        : index.find(query, kind: kind);
    for (final symbol in matches) {
      out.writeln(
        '${symbol.kind.id.padRight(14)} ${symbol.location}  ${symbol.signature}',
      );
    }
    return matches.isEmpty ? 1 : 0;
  }
}

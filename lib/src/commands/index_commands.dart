import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:ritual_cli/src/commands/project_option.dart';

import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:ritual_cli/src/project.dart';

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
      return report(openProject(root).index);
    } on ProjectUnavailable catch (error) {
      err.writeln(error.message);
      return error.exitCode;
    }
  }
}

/// `ritual index [--project <dir>]`: builds or updates `.ritual/index.json`.
class IndexCommand extends _IndexedCommand with ProjectOption {
  IndexCommand({StringSink? out, StringSink? err}) : super(out, err) {
    addProjectOption();
  }

  @override
  final name = 'index';
  @override
  final description = 'Build or update the project symbol index.';
  @override
  String get invocation => 'ritual index [--project <dir>]';

  @override
  Directory get root => projectRootOrArgument;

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
class FindCommand extends _IndexedCommand with ProjectOption {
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
      );
    addProjectOption();
  }

  @override
  final name = 'find';
  @override
  final description = 'Search the symbol index.';
  @override
  String get invocation => 'ritual find <query> [--kind <kind>] [--similar]';

  @override
  Directory get root => projectRoot;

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
      out.writeln(symbol.summary);
    }
    return matches.isEmpty ? 1 : 0;
  }
}

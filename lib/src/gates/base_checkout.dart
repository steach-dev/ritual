import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

const _noInputExitCode = 66; // EX_NOINPUT

/// Runs [body] on the project as it was at [base]: a temporary git worktree with [packages]
/// (defaulting to `taskPackages`) resolved offline, always removed.
Future<T> withBaseCheckout<T>(
  Directory root,
  String base,
  Toolchain toolchain,
  Future<T> Function(Directory project) body, {
  List<String>? packages,
}) async {
  final prefix = (await _git(root, ['rev-parse', '--show-prefix'])).trim();
  final worktree = Directory.systemTemp.createTempSync('ritual_base_');
  try {
    await _git(root, ['worktree', 'add', '--detach', worktree.path, base]);
    final copy = Directory(pathlib.join(worktree.path, prefix));
    final pubGet = [
      ...(detect(copy).usesFlutter ? toolchain.flutter : toolchain.dart),
      'pub', 'get', '--offline', //
    ];
    for (final package in packages ?? taskPackages(copy)) {
      final resolved = await Process.run(
        pubGet.first,
        pubGet.skip(1).toList(),
        workingDirectory: pathlib.join(copy.path, package),
        runInShell: needsShell(pubGet.first),
      );
      if (resolved.exitCode != 0) {
        throw ProjectUnavailable(
          '${pubGet.join(' ')} failed in base checkout ($package): '
          '${'${resolved.stderr}'.trim()}',
          _noInputExitCode,
        );
      }
    }
    return await body(copy);
  } finally {
    await Process.run('git', [
      'worktree',
      'remove',
      '--force',
      worktree.path,
    ], workingDirectory: root.path);
    if (worktree.existsSync()) worktree.deleteSync(recursive: true);
  }
}

Future<String> _git(Directory root, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: root.path,
  );
  if (result.exitCode != 0) {
    throw ProjectUnavailable(
      'git ${arguments.join(' ')} failed: ${result.stderr}',
      _noInputExitCode,
    );
  }
  return result.stdout as String;
}

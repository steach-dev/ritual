import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/contract/criterion.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/toolchain/toolchain.dart';

/// A Dart Frog project at its smallest: the dependency and one route.
void writeDartFrogProject(Directory root) {
  writeFile(
    root,
    'pubspec.yaml',
    'name: frog\nenvironment:\n  sdk: ^3.9.0\ndependencies:\n  dart_frog: ^1.1.0\n',
  );
  writeFile(
    root,
    'routes/index.dart',
    "Response onRequest(RequestContext context) => Response(body: 'hi');\n",
  );
}

/// Writes [content] to [path] under [root], creating folders.
void writeFile(Directory root, String path, String content) {
  final file = File(pathlib.join(root.path, path));
  file.parent.createSync(recursive: true);
  file.writeAsStringSync(content);
}

String readFile(Directory root, String path) =>
    File(pathlib.join(root.path, path)).readAsStringSync();

/// Runs [tool] in [root] and throws when it fails.
Future<void> runOrThrow(
  Directory root,
  String tool,
  List<String> arguments,
) async {
  final result = await Process.run(
    tool,
    arguments,
    workingDirectory: root.path,
    runInShell: needsShell(tool),
  );
  if (result.exitCode != 0) {
    throw ProcessException(
      tool,
      arguments,
      '${result.stdout}${result.stderr}',
      result.exitCode,
    );
  }
}

/// Resolves [root] offline with [tool] (`dart` or `flutter`), then commits it as a fresh git
/// repository: the base a change set is measured against.
Future<void> resolveAndCommit(Directory root, {String tool = 'dart'}) async {
  await runOrThrow(root, tool, ['pub', 'get', '--offline']);
  await commitAll(root);
}

/// Commits everything in [root] (initialising the repository the first time) without
/// resolving packages: enough for gates that only parse and diff.
Future<void> commitAll(Directory root) async {
  await runOrThrow(root, 'git', ['init', '--quiet']);
  await runOrThrow(root, 'git', ['add', '.']);
  await runOrThrow(root, 'git', [
    '-c', 'user.name=ritual', '-c', 'user.email=ritual@example.com', //
    '-c', 'commit.gpgsign=false', 'commit', '--quiet', '-m', 'base',
  ]);
}

/// Runs [gates] on the working tree of [root] against its last commit.
Future<List<GateResult>> runGatesAt(
  Directory root,
  List<Gate> gates, {
  required AnalyzerBaseline baseline,
  TaskScope? scope,
  RitualConfig config = const RitualConfig(),
  Toolchain? toolchain,
  bool fix = false,
  bool affected = false,
}) async => runGates(
  GateContext(
    root: root,
    config: config,
    toolchain: toolchain ?? Toolchain(),
    changes: await ChangeSet.fromGit(root, 'HEAD'),
    baseline: baseline,
    parser: _parser(root, config),
    scope: scope,
    fix: fix,
    affected: affected,
  ),
  gates,
);

FileParser _parser(Directory root, RitualConfig config) {
  final profile = detect(root);
  return FileParser(
    packageName: profile.name,
    generatedGlobs: config.generatedGlobs,
    localPackages: profile.localPackages,
  );
}

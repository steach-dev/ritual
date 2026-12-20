import 'dart:io';

import 'package:path/path.dart' as pathlib;

/// Fixture projects under `fixtures/`, each a real pub package with its own tests.
const fixtureNames = [
  'dart_cli',
  'dart_frog_server',
  'dart_pkg',
  'flutter_bloc_app',
  'flutter_design_system_app',
  'flutter_mix_app',
  'flutter_riverpod_app',
  'jaspr_app',
  'shelf_server',
];

Directory fixtureDir(String name) => Directory(pathlib.join('fixtures', name));

// shortcut: substring check on pubspec, replace with ProjectProfile once feat-003 lands.
bool _isFlutter(Directory dir) => File(
  pathlib.join(dir.path, 'pubspec.yaml'),
).readAsStringSync().contains('sdk: flutter');

/// Resolves dependencies and runs the fixture's own test suite with its own toolchain.
Future<ProcessResult> runFixtureTests(String name) async {
  final dir = fixtureDir(name);
  final tool = _isFlutter(dir) ? 'flutter' : 'dart';
  final useShell = Platform.isWindows && tool != 'dart';
  final get = await Process.run(
    tool,
    ['pub', 'get'],
    workingDirectory: dir.path,
    runInShell: useShell,
  );
  if (get.exitCode != 0) return get;
  return Process.run(
    tool,
    ['test'],
    workingDirectory: dir.path,
    runInShell: useShell,
  );
}

/// Copies fixture [name] into [destination] (without build outputs) so a test can modify it.
void copyFixture(String name, Directory destination) {
  final source = fixtureDir(name);
  for (final entity in source.listSync(recursive: true)) {
    final relative = pathlib.relative(entity.path, from: source.path);
    final posix = relative.replaceAll('\\', '/');
    final isBuildOutput =
        posix.startsWith('build') ||
        posix.startsWith('.dart_tool') ||
        posix.startsWith('.dart_frog');
    if (entity is File && !isBuildOutput) {
      final target = File(pathlib.join(destination.path, relative));
      target.parent.createSync(recursive: true);
      entity.copySync(target.path);
    }
  }
}

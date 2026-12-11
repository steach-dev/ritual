import 'dart:io';

/// Fixture projects under `fixtures/`, each a real pub package with its own tests.
const fixtureNames = [
  'dart_cli',
  'dart_pkg',
  'flutter_bloc_app',
  'flutter_riverpod_app',
  'shelf_server',
];

Directory fixtureDir(String name) => Directory('fixtures/$name');

// shortcut: substring check on pubspec, replace with ProjectProfile once feat-003 lands.
bool _isFlutter(Directory dir) => File(
  '${dir.path}/pubspec.yaml',
).readAsStringSync().contains('sdk: flutter');

/// Resolves dependencies and runs the fixture's own test suite with its own toolchain.
Future<ProcessResult> runFixtureTests(String name) async {
  final dir = fixtureDir(name);
  final tool = _isFlutter(dir) ? 'flutter' : 'dart';
  final get = await Process.run(tool, [
    'pub',
    'get',
  ], workingDirectory: dir.path);
  if (get.exitCode != 0) return get;
  return Process.run(tool, ['test'], workingDirectory: dir.path);
}

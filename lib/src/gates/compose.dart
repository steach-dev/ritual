import 'dart:io';

import 'package:path/path.dart' as pathlib;

const _composeFiles = [
  'docker-compose.yaml',
  'docker-compose.yml',
  'compose.yaml',
  'compose.yml',
];

/// Runs [body] with the project's compose services up, for servers that need a database.
/// Services that were already running are left running; ones started here are stopped again.
/// `down` never removes volumes, so local data survives. Returns why the services could not
/// start (then [body] does not run), or null.
Future<String?> withCompose(
  Directory root,
  Future<void> Function() body, {
  List<String> docker = const ['docker'],
}) async {
  final hasFile = _composeFiles.any(
    (name) => File(pathlib.join(root.path, name)).existsSync(),
  );
  if (!hasFile) {
    await body();
    return null;
  }
  Future<ProcessResult> compose(List<String> arguments) => Process.run(
    docker.first,
    [...docker.skip(1), 'compose', ...arguments],
    workingDirectory: root.path,
  );

  final ProcessResult running;
  try {
    running = await compose(['ps', '--quiet']);
  } on ProcessException catch (error) {
    return 'could not start ${docker.first} (${error.message.trim()})';
  }
  final wasUp = '${running.stdout}'.trim().isNotEmpty;
  try {
    final up = await compose(['up', '--detach', '--wait']);
    if (up.exitCode != 0) return 'docker compose up failed: ${up.stderr}';
    await body();
    return null;
  } finally {
    if (!wasUp) await compose(['down']);
  }
}

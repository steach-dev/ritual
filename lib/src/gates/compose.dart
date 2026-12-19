import 'dart:async';
import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/gates/gate.dart';

const _composeUpTimeout = Duration(seconds: 120);

const _composeFiles = [
  'docker-compose.yaml',
  'docker-compose.yml',
  'compose.yaml',
  'compose.yml',
];

/// Whether the project at [root] declares compose services.
bool hasComposeFile(Directory root) => _composeFiles.any(
  (name) => File(pathlib.join(root.path, name)).existsSync(),
);

/// Runs [body] with the project's compose services up, for servers that need a database.
/// Services that were already running are left running; ones started here are stopped again.
/// `down` never removes volumes, so local data survives. Returns why the services could not
/// start (then [body] does not run), or null.
Future<String?> withCompose(
  Directory root,
  Future<void> Function() body, {
  List<String> docker = const ['docker'],
}) async {
  if (!hasComposeFile(root)) {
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
    final up = await compose(['up', '--detach', '--wait']).timeout(
      _composeUpTimeout,
      onTimeout: () => ProcessResult(
        0,
        -1,
        '',
        'timed out after ${_composeUpTimeout.inSeconds} s',
      ),
    );
    if (up.exitCode != 0) return 'docker compose up failed: ${up.stderr}';
    await body();
    return null;
  } finally {
    if (!wasUp) await compose(['down']);
  }
}

/// Runs [gate] with the compose services up: a Serverpod project's tests need its database.
class ComposeGate implements Gate {
  const ComposeGate(this.gate, {this.docker = const ['docker']});

  final Gate gate;
  final List<String> docker;

  @override
  GateId get id => gate.id;

  @override
  Future<GateResult> run(GateContext context) async {
    late GateResult result;
    final failure = await withCompose(
      context.root,
      () async => result = await gate.run(context),
      docker: docker,
    );
    if (failure == null) return result;
    return GateResult(
      id,
      Verdict.fail,
      detail: 'GATE ${id.name} FAILED: $failure',
      failures: [(gate: id, file: 'compose', code: 'services_not_started')],
    );
  }
}

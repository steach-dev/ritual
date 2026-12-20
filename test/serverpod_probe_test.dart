@TestOn('!windows')
library;

import 'dart:io';

import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/probe_gate.dart';
import 'package:test/test.dart';

import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

/// Stands in for a Serverpod server: it serves only on the port Serverpod reads.
const _server = '''
import 'dart:io';

Future<void> main() async {
  final port = int.parse(Platform.environment['SERVERPOD_API_SERVER_PORT']!);
  final server = await HttpServer.bind('127.0.0.1', port);
  await for (final request in server) {
    await request.response.close();
  }
}
''';

/// A fake `docker`: logs each call; `ps` lists a container when `already-up` exists.
const _docker = '''
echo "\$*" >> docker.log
if [ "\$2" = ps ] && [ -f already-up ]; then echo abc123; fi
''';

const _probe = HttpProbe(
  method: HttpMethod.get,
  path: '/',
  status: 200,
  criterion: 'A1',
);

Future<(GateResult, List<String>)> _probeWith(Directory root) async {
  final results = await runGatesAt(root, [
    ProbesGate(
      detect(root),
      const [],
      const [_probe],
      docker: const ['sh', 'docker.sh'],
    ),
  ], baseline: AnalyzerBaseline.empty);
  return (results.single, readFile(root, 'docker.log').trim().split('\n'));
}

void main() {
  group('Given a Serverpod server with a compose file', () {
    final project = tempDirPerTest('ritual_compose_');
    setUp(() async {
      writeFile(
        project(),
        'pubspec.yaml',
        'name: notes_server\nenvironment:\n  sdk: ^3.9.0\n'
            'dependencies:\n  serverpod: ^3.4.0\n',
      );
      writeFile(project(), 'bin/main.dart', _server);
      writeFile(project(), 'docker-compose.yaml', 'services: {}\n');
      writeFile(project(), 'docker.sh', _docker);
      await commitAll(project());
    });

    group('When the services are down', () {
      late GateResult result;
      late List<String> calls;
      setUp(() async => (result, calls) = await _probeWith(project()));

      test('Then G9 passes against the started server', () {
        expect(result.verdict, Verdict.pass, reason: result.detail);
      });

      test('Then the services it started are stopped, keeping volumes', () {
        expect(calls.last, 'compose down');
      });
    });

    group('When the services were already up', () {
      late List<String> calls;
      setUp(() async {
        writeFile(project(), 'already-up', '');
        (_, calls) = await _probeWith(project());
      });

      test('Then they are left running', () {
        expect(calls, isNot(contains('compose down')));
      });
    });
  });
}

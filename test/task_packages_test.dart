import 'dart:io';

import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/gates/analyze_gate.dart';
import 'package:ritual_cli/src/gates/changes.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/test_gates.dart';
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

void main() {
  group('Given a repository holding a Serverpod server and its client', () {
    final repo = tempDirPerTest('ritual_packages_');
    late Directory server;
    setUp(() async {
      server = Directory('${repo().path}/notes_server');
      writeFile(
        repo(),
        'notes_server/pubspec.yaml',
        'name: notes_server\nenvironment:\n  sdk: ^3.9.0\n'
            'dependencies:\n  serverpod: ^3.4.0\n',
      );
      writeFile(repo(), 'notes_server/lib/server.dart', '// one\n');
      writeFile(repo(), 'notes_client/pubspec.yaml', 'name: notes_client\n');
      writeFile(repo(), 'notes_client/lib/client.dart', '// one\n');
      await commitAll(repo());
    });

    group('When a file is edited in each package', () {
      late ChangeSet changes;
      setUp(() async {
        writeFile(repo(), 'notes_server/lib/server.dart', '// two\n');
        writeFile(repo(), 'notes_client/lib/client.dart', '// two\n');
        changes = await ChangeSet.fromGit(
          server,
          'HEAD',
          packages: taskPackages(server),
        );
      });

      test('Then both are listed relative to the server', () {
        expect(changes.paths, {
          'lib/server.dart',
          '../notes_client/lib/client.dart',
        });
      });

      test('Then the sibling file can be read at the base ref', () async {
        expect(
          await readAtRef(server, 'HEAD', '../notes_client/lib/client.dart'),
          '// one\n',
        );
      });
    });
  });

  group('Given a Serverpod server with a client package beside it', () {
    final repo = tempDirPerTest('ritual_siblings_');
    late Directory server;
    setUp(() async {
      server = Directory('${repo().path}/notes_server');
      writeFile(
        server,
        'pubspec.yaml',
        'name: notes_server\nenvironment:\n  sdk: ^3.9.0\n'
            'dependencies:\n  serverpod: ^3.4.0\n',
      );
      final client = Directory('${repo().path}/notes_client')..createSync();
      copyFixture('dart_pkg', client);
      writeFile(client, 'lib/note_client.dart', 'class NoteClient {}\n');
      writeFile(repo(), '.gitignore', '.dart_tool/\n');
      await runOrThrow(client, 'dart', ['pub', 'get', '--offline']);
      await commitAll(repo());
      // Written after the commit: a test already broken there would only warn.
      writeFile(
        client,
        'test/broken_test.dart',
        "import 'package:test/test.dart';\n"
            "void main() => test('Then the client breaks', () => expect(1, 2));\n",
      );
    });

    group('When the server project is opened', () {
      late List<String> files;
      setUp(
        () => files = [
          for (final symbol in openProject(server).index.find('NoteClient'))
            symbol.file,
        ],
      );

      test('Then the index finds the symbols of the client', () {
        expect(files, ['../notes_client/lib/note_client.dart']);
      });
    });

    group('When the tests gate runs', () {
      late GateResult result;
      setUp(() async {
        result = (await runGatesAt(server, [
          TestsGate(TestRunner.dart, TestReport()),
        ], baseline: AnalyzerBaseline.empty)).single;
      });

      test('Then it fails on the failing client test', () {
        expect(result.failures.map((failure) => (failure.file, failure.code)), [
          ('../notes_client/test/broken_test.dart', 'Then the client breaks'),
        ]);
      });
    });
  });
}

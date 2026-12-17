import 'dart:io';

import 'package:ritual/src/detect/detect.dart';
import 'package:ritual/src/gates/changes.dart';
import 'package:test/test.dart';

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
}

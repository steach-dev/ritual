import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/cli.dart';
import 'package:ritual_cli/src/config/config.dart';
import 'package:ritual_cli/src/detect/detect.dart';
import 'package:ritual_cli/src/index/file_parser.dart';
import 'package:ritual_cli/src/index/index_model.dart';
import 'package:ritual_cli/src/index/project_index.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/golden.dart';
import 'helpers/temp_dir.dart';

void main() {
  group('Given the flutter_riverpod_app fixture', () {
    late ProjectIndex index;
    setUp(() => index = _build(fixtureDir('flutter_riverpod_app')));

    group('When its symbols are listed', () {
      late String listing;
      setUp(
        () => listing = [
          for (final symbol in index.symbols)
            '${symbol.kind.id} ${symbol.name} ${symbol.location}',
        ].join('\n'),
      );

      test(
        'Then the listing equals test/goldens/index_flutter_riverpod_app.txt',
        () {
          expectGolden(listing, 'test/goldens/index_flutter_riverpod_app.txt');
        },
      );
    });

    group('When tests are asked for the repository the screen imports', () {
      late Set<String> tests;
      setUp(
        () => tests = index.testsFor(
          'lib/features/profile/data/profile_repository.dart',
        ),
      );

      test(
        'Then the screen test, which reaches it transitively, is returned',
        () {
          expect(tests, {'test/features/profile/profile_screen_test.dart'});
        },
      );
    });

    group('When tests are asked for the generated freezed part', () {
      late Set<String> tests;
      setUp(
        () => tests = index.testsFor(
          'lib/features/profile/domain/profile.freezed.dart',
        ),
      );

      test('Then the tests of its owner library are returned', () {
        expect(tests, {'test/features/profile/profile_screen_test.dart'});
      });
    });

    group('When importers are asked for the generated freezed part', () {
      late Set<String> importers;
      setUp(
        () => importers = index.importers(
          'lib/features/profile/domain/profile.freezed.dart',
        ),
      );

      test('Then the importers of its owner library are returned', () {
        expect(
          importers,
          contains('lib/features/profile/data/profile_repository.dart'),
        );
      });
    });
  });

  group('Given a widget extending a project base widget', () {
    final project = _givenProject({
      'lib/base.dart':
          "import 'package:flutter/widgets.dart';\n"
          'abstract class BaseCard extends StatelessWidget {}\n',
      'lib/card.dart':
          "import 'base.dart';\nclass ProfileCard extends BaseCard {}\n",
    });
    group('When it is indexed', () {
      final kinds = _whenKindsIndexed(project);

      test('Then both the base and the subclass are widgets', () {
        expect(kinds(), {
          'BaseCard': SymbolKind.widget,
          'ProfileCard': SymbolKind.widget,
        });
      });
    });
  });

  group(
    'Given top-level variables holding a plain Provider and a plain value',
    () {
      final project = _givenProject({
        'lib/providers.dart':
            'final counterProvider = Provider<int>((ref) => 0);\n'
            'final limit = 3;\n',
      });
      group('When they are indexed', () {
        final kinds = _whenKindsIndexed(project);

        test('Then the Provider is a provider and the value a variable', () {
          expect(kinds(), {
            'counterProvider': SymbolKind.provider,
            'limit': SymbolKind.variable,
          });
        });
      });
    },
  );

  group('Given private and public declarations', () {
    final project = _givenProject({
      'lib/api.dart': 'class Api {}\nclass _Cache {}\nvoid _log() {}\n',
    });
    group('When they are indexed', () {
      final kinds = _whenKindsIndexed(project);

      test('Then only the public one is indexed', () {
        expect(kinds().keys, ['Api']);
      });
    });
  });

  group('Given dart files under .dart_tool, build and a nested package', () {
    final project = _givenProject({
      'lib/kept.dart': 'class Kept {}\n',
      '.dart_tool/tool.dart': 'class Tool {}\n',
      'build/out.dart': 'class Out {}\n',
      'example/pubspec.yaml': 'name: example\n',
      'example/lib/main.dart': 'class Example {}\n',
    });
    group('When the project is indexed', () {
      late ProjectIndex index;
      setUp(() => index = _build(project()));

      test('Then only the project file is indexed', () {
        expect(index.files.keys, ['lib/kept.dart']);
      });
    });
  });

  group('Given an indexed project in which one of two files then changes', () {
    final project = _givenProject({
      'lib/one.dart': 'class One {}\n',
      'lib/two.dart': 'class Two {}\n',
    });
    late ProjectIndex updated;
    setUp(() {
      final previous = _build(project());
      File(
        pathlib.join(project().path, 'lib/two.dart'),
      ).writeAsStringSync('class Three {}\n');
      updated = _build(project(), previous: previous);
    });

    group('When it is re-indexed from the previous index', () {
      test('Then only the changed file is parsed again', () {
        expect(updated.reparsed, 1);
      });
      test("Then the changed file's new symbol replaces its old one", () {
        expect([
          for (final symbol in updated.symbols) symbol.name,
        ], unorderedEquals(['One', 'Three']));
      });
    });
  });

  group(
    'Given a cached index entry whose mtime and size match the file on disk',
    () {
      final project = _givenProject({'lib/one.dart': 'class One {}\n'});
      late ProjectIndex rebuilt;
      setUp(() {
        final file = File(pathlib.join(project().path, 'lib/one.dart'));
        final stat = file.statSync();
        final cached = ProjectIndex([
          IndexedFile(
            path: 'lib/one.dart',
            hash: 'stale-hash-ignored-when-stat-matches',
            dependencies: const [],
            symbols: const [
              IndexedSymbol(
                name: 'CachedOne',
                kind: SymbolKind.classType,
                signature: 'class CachedOne',
                file: 'lib/one.dart',
                line: 1,
              ),
            ],
            mtimeMs: stat.modified.millisecondsSinceEpoch,
            length: stat.size,
          ),
        ]);
        rebuilt = _build(project(), previous: cached);
      });

      group('When the index is rebuilt from that cache', () {
        test(
          'Then the file is reused via stat without re-reading or parsing',
          () {
            expect(rebuilt.reparsed, 0);
            expect(
              [for (final symbol in rebuilt.symbols) symbol.name],
              ['CachedOne'],
            );
          },
        );
      });
    },
  );

  group('Given an index saved to disk', () {
    final project = _givenProject({
      'lib/repo.dart': '/// Loads users.\nclass UserRepo extends Base {}\n',
    });
    late ProjectIndex saved;
    setUp(() => saved = _build(project())..save(project()));

    group('When it is loaded back', () {
      late ProjectIndex? loaded;
      setUp(() => loaded = ProjectIndex.load(project()));

      test('Then it holds the same files and symbols', () {
        expect(loaded?.toJson(), saved.toJson());
      });
    });

    group('When the cache file is corrupt and then loaded', () {
      late ProjectIndex? loaded;
      setUp(() {
        File(
          pathlib.join(project().path, ProjectIndex.cachePath),
        ).writeAsStringSync('{"version":');
        loaded = ProjectIndex.load(project());
      });

      test(
        'Then nothing is loaded, so the index is rebuilt instead of crashing',
        () {
          expect(loaded, isNull);
        },
      );
    });

    group(
      'When the cache was written by another format version and then loaded',
      () {
        late ProjectIndex? loaded;
        setUp(() {
          File(
            pathlib.join(project().path, ProjectIndex.cachePath),
          ).writeAsStringSync('{"version":0,"files":[]}');
          loaded = ProjectIndex.load(project());
        });

        test('Then nothing is loaded, so stale entries are not reused', () {
          expect(loaded, isNull);
        });
      },
    );
  });

  group(
    'Given widgets named with the same words in another order or with a noise word',
    () {
      final project = _givenProject({
        'lib/buttons.dart':
            'class AppPrimaryButton extends StatelessWidget {}\n'
            'class ButtonPrimary extends StatelessWidget {}\n'
            'class SecondaryButton extends StatelessWidget {}\n',
      });
      group('When widgets similar to PrimaryButton are asked for', () {
        late List<String> names;
        setUp(
          () => names = [
            for (final symbol in _build(
              project(),
            ).similar('PrimaryButton', kind: SymbolKind.widget))
              symbol.name,
          ],
        );

        test(
          'Then the reorderings and noise-word variants match, other buttons do not',
          () {
            expect(
              names,
              unorderedEquals(['AppPrimaryButton', 'ButtonPrimary']),
            );
          },
        );
      });
    },
  );

  group('Given symbols that contain a query at different positions', () {
    final project = _givenProject({
      'lib/bars.dart':
          'class PrimaryButton {}\nclass ButtonBar {}\nclass Button {}\n',
    });
    group('When the query is searched', () {
      late List<String> names;
      setUp(
        () => names = [
          for (final symbol in _build(project()).find('button')) symbol.name,
        ],
      );

      test(
        'Then the exact match comes first, then prefixes, then the rest',
        () {
          expect(names, ['Button', 'ButtonBar', 'PrimaryButton']);
        },
      );
    });
  });

  group('Given a directory without a pubspec', () {
    final project = tempDirPerTest('ritual_index_');
    group('When `ritual index` runs on it', () {
      late int? exitCode;
      setUp(
        () async => exitCode = await buildCli().run(['index', project().path]),
      );

      test('Then it exits with EX_NOINPUT', () {
        expect(exitCode, 66);
      });
    });
  });

  group('Given a project', () {
    final project = _givenProject({'lib/api.dart': 'class Api {}\n'});
    group('When `ritual index` runs on it', () {
      setUp(() async => buildCli().run(['index', project().path]));

      test('Then the index is saved under .ritual/', () {
        expect(ProjectIndex.load(project())?.files.keys, ['lib/api.dart']);
      });
    });

    group('When `ritual find` finds nothing', () {
      late int? exitCode;
      setUp(
        () async => exitCode = await buildCli().run([
          'find',
          '--project',
          project().path,
          'Missing',
        ]),
      );

      test('Then it exits non-zero so scripts can tell', () {
        expect(exitCode, 1);
      });
    });
  });
}

ProjectIndex _build(Directory root, {ProjectIndex? previous}) =>
    ProjectIndex.build(
      root,
      FileParser(
        packageName: detect(root).name,
        generatedGlobs: RitualConfig.defaultGeneratedGlobs,
      ),
      previous: previous,
    );

/// A temp project named `app` holding [files] (project-relative path → content).
Directory Function() _givenProject(Map<String, String> files) {
  final dir = tempDirPerTest('ritual_index_');
  setUp(() {
    for (final MapEntry(key: path, value: content) in {
      'pubspec.yaml': 'name: app\n',
      ...files,
    }.entries) {
      File(pathlib.join(dir().path, path))
        ..createSync(recursive: true)
        ..writeAsStringSync(content);
    }
  });
  return dir;
}

Map<String, SymbolKind> Function() _whenKindsIndexed(
  Directory Function() project,
) {
  late Map<String, SymbolKind> kinds;
  setUp(
    () => kinds = {
      for (final symbol in _build(project()).symbols) symbol.name: symbol.kind,
    },
  );
  return () => kinds;
}

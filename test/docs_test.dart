import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual/src/config/config_reader.dart';
import 'package:ritual/src/contract/contract.dart';
import 'package:test/test.dart';

/// Every page a reader or an agent can follow links from.
List<File> _pages() => [
  File('README.md'),
  File('llms.txt'),
  File('CONTRIBUTING.md'),
  File('SECURITY.md'),
  ...Directory('doc')
      .listSync(recursive: true)
      .whereType<File>()
      .where((file) => file.path.endsWith('.md')),
];

final _link = RegExp(r'\]\(([^)#\s]+)');

String _yamlExample(String page) => RegExp(
  r'```yaml\n(.*?)```',
  dotAll: true,
).firstMatch(File(page).readAsStringSync())!.group(1)!;

void main() {
  group('Given the documentation pages', () {
    group('When their relative links are followed', () {
      late List<String> broken;
      setUp(() {
        broken = [
          for (final page in _pages())
            for (final match in _link.allMatches(page.readAsStringSync()))
              if (!match[1]!.contains(':') &&
                  FileSystemEntity.typeSync(
                        pathlib.join(pathlib.dirname(page.path), match[1]),
                      ) ==
                      FileSystemEntityType.notFound)
                '${page.path} -> ${match[1]}',
        ];
      });
      test('Then every target exists', () => expect(broken, isEmpty));
    });
  });

  group('Given the ritual.yaml reference example', () {
    group('When it is parsed', () {
      late ConfigResult result;
      setUp(
        () =>
            result = parseConfig(_yamlExample('doc/reference/ritual-yaml.md')),
      );
      test('Then it is accepted', () {
        expect(result, isA<ConfigLoaded>(), reason: '$result');
      });
    });
  });

  group('Given the contract reference example', () {
    group('When it is parsed', () {
      late ContractResult result;
      setUp(
        () => result = parseContract(_yamlExample('doc/reference/contract.md')),
      );
      test('Then it is accepted', () {
        expect(result, isA<ContractParsed>());
      });
    });
  });
}

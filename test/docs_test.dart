import 'dart:io';

import 'package:args/command_runner.dart';
import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/cli.dart';
import 'package:ritual_cli/src/config/config_reader.dart';
import 'package:ritual_cli/src/contract/contract.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/mcp/server.dart';
import 'package:test/test.dart';

const _reference = 'site/src/content/docs/reference';

/// Pages a reader or an agent follows relative links from. Links between site pages are
/// checked by the site build instead.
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

/// Links that name a file on the main branch, so the file must be in this checkout.
final _rawLink = RegExp(
  r'https://raw\.githubusercontent\.com/steach-dev/ritual/main/([^)#\s]+)',
);

String _referencePage(String name) {
  final page = File('$_reference/$name.md');
  return (page.existsSync() ? page : File('${page.path}x'))
      .readAsStringSync()
      .replaceAll('\r\n', '\n');
}

/// What the commands page lacks for [command] and everything under it: a `### ritual …`
/// section for each command, naming each of its options.
Iterable<String> _undocumented(
  Command<int> command,
  String path,
  String page,
) sync* {
  if (command.subcommands.isEmpty) {
    final heading = '### ritual $path\n';
    final start = page.indexOf(heading);
    if (start < 0) {
      yield 'ritual $path';
      return;
    }
    final section = page
        .substring(start + heading.length)
        .split(RegExp(r'^##', multiLine: true))
        .first;
    for (final MapEntry(:key, value: spec)
        in command.argParser.options.entries) {
      if (key != 'help' && !spec.hide && !section.contains('| `--$key')) {
        yield 'ritual $path --$key';
      }
    }
  }
  for (final sub in command.subcommands.entries) {
    yield* _undocumented(sub.value, '$path ${sub.key}', page);
  }
}

String _yamlExample(String page) => RegExp(
  r'```yaml\n(.*?)```',
  dotAll: true,
).firstMatch(File(page).readAsStringSync().replaceAll('\r\n', '\n'))!.group(1)!;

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
        () => result = parseConfig(_yamlExample('$_reference/ritual-yaml.md')),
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
        () => result = parseContract(_yamlExample('$_reference/contract.md')),
      );
      test('Then it is accepted', () {
        expect(result, isA<ContractParsed>());
      });
    });
  });

  group('Given the links to files on the main branch', () {
    group('When their paths are looked up', () {
      late List<String> missing;
      setUp(() {
        missing = [
          for (final page in ['README.md', 'llms.txt'])
            for (final match in _rawLink.allMatches(
              File(page).readAsStringSync(),
            ))
              if (!File(match[1]!).existsSync()) '$page -> ${match[1]}',
        ];
      });
      test('Then every file exists', () => expect(missing, isEmpty));
    });
  });

  group('Given the commands reference', () {
    group('When it is compared with the command line', () {
      late List<String> missing;
      setUp(() {
        final page = _referencePage('commands');
        missing = [
          for (final command in buildCli().commands.entries)
            ..._undocumented(command.value, command.key, page),
        ];
      });
      test('Then every command and option is listed', () {
        expect(missing, isEmpty);
      });
    });
  });

  group('Given the gates reference', () {
    group('When it is compared with the gates', () {
      late List<GateId> missing;
      setUp(() {
        final page = _referencePage('gates');
        missing = [
          for (final gate in GateId.values)
            if (!page.contains('| ${gate.number} | `${gate.name}` |')) gate,
        ];
      });
      test('Then every gate is listed', () => expect(missing, isEmpty));
    });
  });

  group('Given the MCP tools reference', () {
    group('When it is compared with the served tools', () {
      late List<String> missing;
      setUp(() {
        final page = _referencePage('mcp-tools');
        missing = [
          for (final tool in RitualTool.values)
            if (!page.contains('| `${tool.id}` |')) tool.id,
        ];
      });
      test('Then every tool is listed', () => expect(missing, isEmpty));
    });
  });
}

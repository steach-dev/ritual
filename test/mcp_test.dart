import 'dart:async';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:ritual_cli/src/mcp/server.dart';
import 'package:stream_channel/stream_channel.dart';
import 'package:test/test.dart';

import 'helpers/fixtures.dart';
import 'helpers/git_project.dart';
import 'helpers/temp_dir.dart';

void main() {
  group('Given an MCP client connected to ritual mcp on a riverpod fixture copy', () {
    final project = tempDirPerTest('ritual_mcp_');
    final server = _givenConnectedClient(project, copy: 'flutter_riverpod_app');

    group('When the tools are listed', () {
      late List<String> names;
      setUp(
        () async => names = [
          for (final tool in (await server().listTools(
            ListToolsRequest(),
          )).tools)
            tool.name,
        ],
      );

      test('Then every Ritual tool is offered', () {
        expect(names, [for (final tool in RitualTool.values) tool.id]);
      });
    });

    group('When ritual_find is called with "Profile"', () {
      final result = _whenCalled(server, 'ritual_find', {'query': 'Profile'});

      test('Then the profile screen widget is in the answer', () {
        expect(
          _text(result()),
          contains(
            'widget         lib/features/profile/presentation/profile_screen.dart:6',
          ),
        );
      });
    });

    group('When ritual_dependents is called for the repository', () {
      final result = _whenCalled(server, 'ritual_dependents', {
        'path': 'lib/features/profile/data/profile_repository.dart',
      });

      test('Then the screen test that covers it is listed', () {
        expect(
          _text(result()),
          contains('Tests:\n- test/features/profile/profile_screen_test.dart'),
        );
      });
    });

    group('When ritual_contract_check gets a contract with an empty scope', () {
      final result = _whenCalled(server, 'ritual_contract_check', {
        'contract':
            'id: avatar\nkind: feature\ngoal: Show the avatar.\n'
            'acceptance:\n  - {id: A1, text: Avatar shows, verify: widget_test}\n'
            'scope:\n  allow: []\n',
      });

      test('Then the empty scope is reported at its path', () {
        expect(
          _text(result()),
          contains('scope.allow: at least one path glob'),
        );
      });
    });

    group(
      'When ritual_verify is called on a copy that is not a git repository',
      () {
        final result = _whenCalled(server, 'ritual_verify', {});

        test('Then the git failure comes back as the tool error', () {
          expect(
            _text(result()),
            contains('git: warning: Not a git repository'),
          );
        });
      },
    );

    group('When ritual_skills is called for the project', () {
      final result = _whenCalled(server, 'ritual_skills', {});

      test('Then matching Dart and Flutter skills are returned', () {
        expect(_text(result()), contains('# Riverpod 3'));
      });
    });

    group('When ritual_conventions is called without ritual.yaml', () {
      final result = _whenCalled(server, 'ritual_conventions', {});

      test('Then detected layers and a one-line init tip are returned', () {
        expect(_text(result()), contains('presentation'));
        expect(_text(result()), contains('ritual init --yes'));
      });
    });

    group('When ritual_context is called without ritual.yaml', () {
      final result = _whenCalled(server, 'ritual_context', {
        'goal': 'update profile screen',
      });

      test('Then the pack includes the one-line init tip', () {
        expect(_text(result()), contains('ritual init --yes'));
      });
    });

    group('When ritual_find is called with limit 1', () {
      final result = _whenCalled(server, 'ritual_find', {
        'query': 'Profile',
        'limit': 1,
      });

      test('Then results are capped with a continuation note', () {
        expect(_text(result()), contains('... and '));
      });
    });

    group('When ritual_find is called with an empty query', () {
      final result = _whenCalled(server, 'ritual_find', {'query': ''});

      test('Then the call is reported as a tool error', () {
        expect(result().isError, isTrue);
      });
    });
  });

  group(
    'Given an MCP client on a committed Dart package with an analyzer error added',
    () {
      final project = tempDirPerTest('ritual_mcp_');
      final server = _givenConnectedClient(project, copy: 'dart_pkg');
      setUp(() async {
        await resolveAndCommit(project());
        writeFile(project(), 'lib/src/broken.dart', 'int broken() => "x";\n');
      });

      group('When ritual_verify is called', () {
        final result = _whenCalled(server, 'ritual_verify', {});

        test('Then its structured content reports the change as blocked', () {
          expect(result().structuredContent?['blocked'], isTrue);
        });
      });
    },
    tags: ['slow'],
  );

  group(
    'Given an MCP client connected to ritual mcp on a directory without a pubspec',
    () {
      final project = tempDirPerTest('ritual_mcp_');
      final server = _givenConnectedClient(project);

      group('When ritual_conventions is called', () {
        final result = _whenCalled(server, 'ritual_conventions', {});

        test('Then the call is a tool error naming the missing pubspec', () {
          expect(_text(result()), contains('No pubspec.yaml'));
        });
      });
    },
  );
}

/// Given-step: a client initialised against a [RitualMcpServer] over in-memory channels.
ServerConnection Function() _givenConnectedClient(
  Directory Function() project, {
  String? copy,
}) {
  late ServerConnection connection;
  setUp(() async {
    if (copy != null) copyFixture(copy, project());
    final toServer = StreamController<String>();
    final toClient = StreamController<String>();
    RitualMcpServer(
      StreamChannel<String>.withCloseGuarantee(toServer.stream, toClient.sink),
      root: project(),
    );
    final client = MCPClient(Implementation(name: 'test', version: '0.0.0'));
    connection = client.connectServer(
      StreamChannel<String>.withCloseGuarantee(toClient.stream, toServer.sink),
    );
    await connection.initialize(
      InitializeRequest(
        protocolVersion: ProtocolVersion.latestSupported,
        capabilities: client.capabilities,
        clientInfo: client.implementation,
      ),
    );
    connection.notifyInitialized();
    addTearDown(client.shutdown);
  });
  return () => connection;
}

CallToolResult Function() _whenCalled(
  ServerConnection Function() server,
  String tool,
  Map<String, Object?> arguments,
) {
  late CallToolResult result;
  setUp(
    () async => result = await server().callTool(
      CallToolRequest(name: tool, arguments: arguments),
    ),
  );
  return () => result;
}

String _text(CallToolResult result) => [
  for (final content in result.content)
    if (content case final TextContent text) text.text,
].join('\n');

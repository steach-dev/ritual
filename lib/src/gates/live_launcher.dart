import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:ritual_cli/src/gates/gate.dart';
import 'package:ritual_cli/src/gates/live_gate.dart';
import 'package:ritual_cli/src/version.dart';

/// How long the first screen gets to build before it is judged.
const _settle = Duration(seconds: 5);
const _mcpCallTimeout = Duration(seconds: 90);

/// The default [LiveLauncher]: drives `dart mcp-server` against the macOS desktop target.
/// The app is built first because `launch_app` gives up after 90 seconds, which a cold
/// desktop build exceeds.
Future<LiveRun> launchLiveApp(GateContext context) async {
  final build = [...context.toolchain.flutter, 'build', 'macos', '--debug'];
  final built = await Process.run(
    build.first,
    build.skip(1).toList(),
    workingDirectory: context.root.path,
  );
  if (built.exitCode != 0) {
    return (errors: ['build failed: ${built.stderr}'], screenshot: null);
  }

  final command = [...context.toolchain.dart, 'mcp-server', '--enable', 'all'];
  final server = await Process.start(command.first, command.skip(1).toList());
  server.stderr.drain<void>();
  final client = _RootedClient(context.root);
  try {
    final connection = client.connectServer(
      stdioChannel(input: server.stdout, output: server.stdin),
    );
    await connection.initialize(
      InitializeRequest(
        protocolVersion: ProtocolVersion.latestSupported,
        capabilities: client.capabilities,
        clientInfo: client.implementation,
      ),
    );
    connection.notifyInitialized();
    return await _observe(connection, context.root);
  } finally {
    await client.shutdown();
    server.kill();
  }
}

base class _RootedClient extends MCPClient with RootsSupport {
  _RootedClient(Directory root)
    : super(Implementation(name: 'ritual', version: ritualVersion)) {
    addRoot(Root(uri: root.absolute.uri.toString()));
  }
}

Future<LiveRun> _observe(ServerConnection server, Directory root) async {
  Future<CallToolResult> call(String tool, Map<String, Object?> arguments) =>
      server
          .callTool(CallToolRequest(name: tool, arguments: arguments))
          .timeout(_mcpCallTimeout);

  final launched = await call('launch_app', {
    'root': root.absolute.uri.toString(),
    'device': 'macos',
  });
  if (launched.isError ?? false) {
    return (errors: ['launch failed: ${_text(launched)}'], screenshot: null);
  }
  final app = launched.structuredContent;
  if (app == null) {
    return (
      errors: ['launch failed: missing app metadata (${_text(launched)})'],
      screenshot: null,
    );
  }
  try {
    await call('dtd', {'command': 'connect', 'uri': app['dtdUri']});
    await Future<void>.delayed(_settle);
    final target = {'appUri': app['appUri']};
    final errors = await call('get_runtime_errors', target);
    return (
      errors: runtimeErrors(errors),
      screenshot: await _screenshot(call, target),
    );
  } finally {
    await call('stop_app', {'pid': app['pid']});
  }
}

String _text(CallToolResult result) => [
  for (final content in result.content)
    if (content.isText) (content as TextContent).text,
].join('\n');

/// The message of one error block in a `get_runtime_errors` reply.
final _summary = RegExp(r'\{description: ([^{}\n]*?), type: ErrorSummary');

/// The reply is a header ("Found 1 error:") followed by one block per error.
List<String> runtimeErrors(CallToolResult result) => (result.isError ?? false)
    ? [_text(result)]
    : [
        for (final content in result.content.skip(1))
          if (content.isText)
            _summary.firstMatch((content as TextContent).text)?.group(1) ??
                content.text,
      ];

typedef _Call = Future<CallToolResult> Function(String, Map<String, Object?>);

/// A PNG of the root widget, through the widget inspector: `_flutter.screenshot` cannot capture
/// on macOS. Null when the app can't be captured.
Future<List<int>?> _screenshot(_Call call, Map<String, Object?> target) async {
  Future<Object?> vm(
    String method, [
    String? isolate,
    Map<String, Object?>? arguments,
  ]) async {
    final reply = await call('vm_service', {
      'command': 'callMethod',
      'method': method,
      'isolateId': ?isolate,
      'arguments': ?arguments,
      ...target,
    });
    return (reply.isError ?? false) ? null : jsonDecode(_text(reply));
  }

  if (await vm('getVM') case {
    'isolates': [{'id': final String isolate}, ...],
  }) {
    final root = await vm('ext.flutter.inspector.getRootWidget', isolate, {
      'objectGroup': 'ritual',
    });
    if (root case {'result': {'valueId': final String widget}}) {
      final shot = await vm('ext.flutter.inspector.screenshot', isolate, {
        'id': widget,
        'width': '800',
        'height': '600',
      });
      if (shot case {'result': final String encoded}) {
        return base64Decode(encoded);
      }
    }
  }
  return null;
}

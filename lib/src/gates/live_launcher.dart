import 'dart:convert';
import 'dart:io';

import 'package:dart_mcp/client.dart';
import 'package:dart_mcp/stdio.dart';
import 'package:ritual/src/gates/gate.dart';
import 'package:ritual/src/gates/live_gate.dart';

/// How long the first screen gets to build before it is judged.
const _settle = Duration(seconds: 5);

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
    : super(Implementation(name: 'ritual', version: '0.1.0')) {
    addRoot(Root(uri: root.absolute.uri.toString()));
  }
}

Future<LiveRun> _observe(ServerConnection server, Directory root) async {
  Future<CallToolResult> call(String tool, Map<String, Object?> arguments) =>
      server.callTool(CallToolRequest(name: tool, arguments: arguments));

  final launched = await call('launch_app', {
    'root': root.absolute.uri.toString(),
    'device': 'macos',
  });
  if (launched.isError ?? false) {
    return (errors: ['launch failed: ${_text(launched)}'], screenshot: null);
  }
  final app = launched.structuredContent!;
  try {
    await Future<void>.delayed(_settle);
    final target = {'appUri': app['dtdUri']};
    final errors = await call('get_runtime_errors', target);
    final shot = await call('vm_service', {
      'command': 'callMethod',
      'method': '_flutter.screenshot',
      ...target,
    });
    return (errors: _errors(errors), screenshot: _png(shot));
  } finally {
    await call('stop_app', {'pid': app['pid']});
  }
}

String _text(CallToolResult result) => [
  for (final content in result.content)
    if (content.isText) (content as TextContent).text,
].join('\n');

List<String> _errors(CallToolResult result) {
  final text = _text(result);
  return text.startsWith('No runtime errors') ? const [] : [text];
}

List<int>? _png(CallToolResult result) {
  if (result.isError ?? false) return null;
  return switch (jsonDecode(_text(result))) {
    {'screenshot': final String encoded} => base64Decode(encoded),
    _ => null,
  };
}

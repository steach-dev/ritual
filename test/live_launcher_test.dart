import 'package:dart_mcp/client.dart';
import 'package:ritual_cli/src/gates/live_launcher.dart';
import 'package:test/test.dart';

/// The shape a real `get_runtime_errors` reply has, cut down.
const _block =
    '{type: Event, extensionData: {description: Exception caught by widgets library, '
    'type: _FlutterErrorDetailsNode, properties: [{description: The following StateError:, '
    'type: ErrorDescription}, {description: Bad state: seeded, type: ErrorSummary, level: summary}]}}';

void main() {
  group('Given a runtime-errors reply with one error', () {
    final reply = CallToolResult(
      content: [
        TextContent(text: 'Found 1 error:\n'),
        TextContent(text: _block),
      ],
    );

    group('When it is read', () {
      late List<String> errors;
      setUp(() => errors = runtimeErrors(reply));

      test('Then the error is its summary message', () {
        expect(errors, ['Bad state: seeded']);
      });
    });
  });
}

import 'package:ritual_cli/src/cli.dart';
import 'package:test/test.dart';

void main() {
  group('Given the ritual CLI', () {
    group('When its usage is rendered', () {
      late String usage;
      setUp(() => usage = buildCli().usage);

      test('Then every planned command is listed', () {
        for (final command in [
          'doctor', 'init', 'index', 'find', 'context', //
          'verify', 'task', 'run', 'mcp',
        ]) {
          expect(usage, contains(command));
        }
      });
    });
  });
}

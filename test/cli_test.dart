import 'package:ritual/src/cli.dart';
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

    group('When a not-yet-implemented command runs', () {
      late int? exitCode;
      setUp(() async => exitCode = await buildCli().run(['verify']));

      test('Then it exits with the not-implemented code, not success', () {
        expect(exitCode, notImplementedExitCode);
      });
    });
  });
}

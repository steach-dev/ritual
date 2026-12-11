import 'package:ritual/src/cli.dart';
import 'package:test/test.dart';

void main() {
  test('usage lists every planned command', () {
    final usage = buildCli().usage;
    for (final c in [
      'doctor', 'init', 'index', 'find', 'context', //
      'verify', 'task', 'run', 'mcp',
    ]) {
      expect(usage, contains(c));
    }
  });

  test('stub commands exit with the not-implemented code', () async {
    expect(await buildCli().run(['verify']), notImplementedExitCode);
  });
}

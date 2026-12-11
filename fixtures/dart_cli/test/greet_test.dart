import 'dart:io';

import 'package:dart_cli/greeting.dart';
import 'package:test/test.dart';

void main() {
  test('greeting shouts when asked', () {
    expect(greeting('Ada'), 'Hello, Ada!');
    expect(greeting('Ada', shout: true), 'HELLO, ADA!');
  });

  test('greet without a name prints usage and exits 64', () async {
    final r = await Process.run(Platform.resolvedExecutable, [
      'run',
      'bin/greet.dart',
    ]);
    expect(r.exitCode, 64);
    expect(r.stdout, contains('Usage: greet'));
  });
}

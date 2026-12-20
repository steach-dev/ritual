import 'dart:io';

import 'package:test/test.dart';

/// Expects [actual] to equal the golden file at [path]; `UPDATE_GOLDENS=1` rewrites it first.
void expectGolden(String actual, String path) {
  final normalizedActual = actual.replaceAll('\r\n', '\n');
  final golden = File(path);
  if (Platform.environment['UPDATE_GOLDENS'] == '1') {
    golden
      ..createSync(recursive: true)
      ..writeAsStringSync(normalizedActual);
  }
  expect(
    normalizedActual,
    golden.readAsStringSync().replaceAll('\r\n', '\n'),
    reason: 'golden $path',
  );
}

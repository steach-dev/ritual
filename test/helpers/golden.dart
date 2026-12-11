import 'dart:io';

import 'package:test/test.dart';

/// Expects [actual] to equal the golden file at [path]; `UPDATE_GOLDENS=1` rewrites it first.
void expectGolden(String actual, String path) {
  final golden = File(path);
  if (Platform.environment['UPDATE_GOLDENS'] == '1') {
    golden
      ..createSync(recursive: true)
      ..writeAsStringSync(actual);
  }
  expect(actual, golden.readAsStringSync(), reason: 'golden $path');
}

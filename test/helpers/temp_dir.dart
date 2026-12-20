import 'dart:io';

import 'package:test/test.dart';

/// Gives every test in the enclosing group a fresh, empty temp directory and deletes it after.
/// Call it inside a `group`; read the directory through the returned getter.
Directory Function() tempDirPerTest(String prefix) {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync(prefix));
  tearDown(() {
    if (!dir.existsSync()) return;
    try {
      dir.deleteSync(recursive: true);
    } on FileSystemException {
      // Windows can briefly hold a handle on a terminating child process.
    }
  });
  return () => dir;
}

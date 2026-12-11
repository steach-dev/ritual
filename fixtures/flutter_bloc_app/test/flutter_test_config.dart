import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

// Project-owned test config. Ritual's UI sweep (spike S1) must chain to this, not replace it.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Small, fixed tolerance so goldens survive minor rasterization differences across machines.
  if (goldenFileComparator case LocalFileComparator(:final basedir)) {
    goldenFileComparator = _TolerantComparator(basedir.resolve('_'));
  }
  await testMain();
}

class _TolerantComparator extends LocalFileComparator {
  _TolerantComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    return result.passed || result.diffPercent <= 0.005;
  }
}

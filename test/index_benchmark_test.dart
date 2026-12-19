@Tags(['slow'])
library;

import 'dart:io';

import 'package:path/path.dart' as pathlib;
import 'package:ritual_cli/src/project.dart';
import 'package:test/test.dart';

import 'helpers/temp_dir.dart';

/// PRD FR-5: a 2k-file project indexes cold in < 60 s and updates in < 5 s.
const _fileCount = 2000;

void main() {
  group('Given a $_fileCount-file Flutter project', () {
    final project = tempDirPerTest('ritual_index_bench_');
    setUp(() => _writeProject(project()));

    group('When it is indexed cold', () {
      late Duration elapsed;
      setUp(() => elapsed = _timed(() => openProject(project())));

      test('Then indexing takes under 60 s', () {
        expect(elapsed, lessThan(const Duration(seconds: 60)));
      });
    });

    group('When one file changes after a full index and it is re-indexed', () {
      late Duration elapsed;
      setUp(() {
        openProject(project());
        File(
          pathlib.join(project().path, 'lib/feature_7/widget_7.dart'),
        ).writeAsStringSync('class Changed {}\n');
        elapsed = _timed(() => openProject(project()));
      });

      test('Then the update takes under 5 s', () {
        expect(elapsed, lessThan(const Duration(seconds: 5)));
      });
    });
  });
}

Duration _timed(void Function() action) {
  final watch = Stopwatch()..start();
  action();
  return watch.elapsed;
}

/// Feature folders of a widget, a model and a provider file, each importing the previous one.
void _writeProject(Directory root) {
  File(
    pathlib.join(root.path, 'pubspec.yaml'),
  ).writeAsStringSync('name: bench\n');
  for (var number = 0; number < _fileCount; number++) {
    final previous = number == 0
        ? ''
        : "import 'package:bench/feature_${number - 1}/widget_${number - 1}.dart';\n";
    File(pathlib.join(root.path, 'lib/feature_$number/widget_$number.dart'))
      ..createSync(recursive: true)
      ..writeAsStringSync('''
import 'package:flutter/widgets.dart';
$previous
/// Shows item $number.
class Item${number}View extends StatelessWidget {
  const Item${number}View({super.key, required this.title});

  final String title;

${List.generate(20, (line) => '  int compute$line(int value) => value * $line + $number;').join('\n')}

  @override
  Widget build(BuildContext context) => Text(title);
}

final item${number}Provider = Provider<int>((ref) => $number);
''');
  }
}

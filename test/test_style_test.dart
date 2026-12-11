import 'dart:io';

import 'package:test/test.dart';

/// Enforces the Given-When-Then naming rule from AGENTS.md on every test file.
void main() {
  group('Given every test file under test/', () {
    group('When its group and test descriptions are scanned', () {
      late List<String> violations;
      setUp(() => violations = _gwtViolations(Directory('test')));

      test('Then groups start with Given/When and tests start with Then', () {
        expect(violations, isEmpty, reason: violations.join('\n'));
      });
    });
  });
}

/// The test-framework calls whose descriptions are checked, with the prefix each must start with.
enum _DescribedCall {
  group('^(Given|When) '),
  test('^Then '),
  testWidgets('^Then ');

  const _DescribedCall(this.requiredPrefix);

  final String requiredPrefix;

  bool accepts(String description) =>
      RegExp(requiredPrefix).hasMatch(description);
}

final _callPattern = RegExp(
  '(?<![\\w.])(${_DescribedCall.values.map((call) => call.name).join('|')})'
  // A description followed by a comma, i.e. a real call with a body after it.
  r'''\(\s*(['"])(.*?)\2\s*,''',
);

List<String> _gwtViolations(Directory root) => [
  for (final file in root.listSync(recursive: true).whereType<File>())
    if (file.path.endsWith('_test.dart'))
      for (final match in _callPattern.allMatches(file.readAsStringSync()))
        if (!_DescribedCall.values
            .byName(match.group(1)!)
            .accepts(match.group(3)!))
          '${file.path}: ${match.group(1)}(\'${match.group(3)}\')',
];

import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/version.dart';
import 'package:test/test.dart';

void main() {
  group('Given the Claude Code plugin', () {
    group('When its intake skill is compared with the packaged one', () {
      late String shipped;
      late String packaged;
      setUp(() {
        shipped = File('plugin/skills/ritual-intake/SKILL.md')
            .readAsStringSync();
        packaged = File('lib/agent_skills/ritual-intake/SKILL.md')
            .readAsStringSync();
      });
      test('Then they are identical', () => expect(shipped, packaged));
    });

    group('When its manifest is read', () {
      late Object? manifest;
      setUp(
        () => manifest = jsonDecode(
          File('plugin/.claude-plugin/plugin.json').readAsStringSync(),
        ),
      );
      test('Then its version is the CLI version', () {
        expect(manifest, containsPair('version', ritualVersion));
      });
    });
  });
}

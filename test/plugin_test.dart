import 'dart:convert';
import 'dart:io';

import 'package:ritual_cli/src/intake/bundled_agent_skills.dart';
import 'package:ritual_cli/src/version.dart';
import 'package:test/test.dart';

void main() {
  group('Given the Claude Code plugin', () {
    group('When its intake skill is compared with the packaged one', () {
      late String shipped;
      late String packaged;
      setUp(() {
        shipped = File(
          'plugin/skills/ritual-intake/SKILL.md',
        ).readAsStringSync();
        packaged = File(
          'lib/agent_skills/ritual-intake/SKILL.md',
        ).readAsStringSync();
      });
      test('Then they are identical to the packaged and embedded copies', () {
        expect(shipped, packaged);
        expect(bundledIntakeSkill, packaged);
      });
    });

    group('When its verify skill is compared with the packaged one', () {
      late String shipped;
      late String packaged;
      setUp(() {
        shipped = File(
          'plugin/skills/ritual-verify/SKILL.md',
        ).readAsStringSync();
        packaged = File(
          'lib/agent_skills/ritual-verify/SKILL.md',
        ).readAsStringSync();
      });
      test('Then they are identical to the packaged and embedded copies', () {
        expect(shipped, packaged);
        expect(bundledVerifySkill, packaged);
      });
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

    group('When its hooks and marketplace JSON are parsed', () {
      late Object? hooks;
      late Object? marketplace;
      setUp(() {
        hooks = jsonDecode(File('plugin/hooks/hooks.json').readAsStringSync());
        marketplace = jsonDecode(
          File('.claude-plugin/marketplace.json').readAsStringSync(),
        );
      });

      test('Then hooks.json is valid JSON with a 600s stop hook', () {
        expect(jsonEncode(hooks), contains('"timeout":600'));
      });

      test('Then marketplace.json is valid JSON', () {
        expect(marketplace, isA<Map<String, Object?>>());
      });
    });
  });
}

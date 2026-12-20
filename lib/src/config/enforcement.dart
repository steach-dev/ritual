/// Strictness preset controlling which quality checks block vs warn.
enum EnforcementPreset {
  relaxed('relaxed'),
  standard('standard'),
  strict('strict');

  const EnforcementPreset(this.id);

  final String id;

  static EnforcementPreset? byId(String id) =>
      values.where((preset) => preset.id == id).firstOrNull;
}

/// How an enforceable check behaves when it finds an issue.
enum EnforcementLevel {
  block('block'),
  warn('warn'),
  off('off');

  const EnforcementLevel(this.id);

  final String id;

  static EnforcementLevel? byId(String id) =>
      values.where((level) => level.id == id).firstOrNull;
}

/// Configurable code-quality checks whose severity can be tuned in `ritual.yaml`.
enum EnforcedCheck {
  format('format'),
  reuse('reuse'),
  style('style'),
  rawWidget('raw_widget'),
  quality('quality'),
  qualitySoft('quality_soft'),
  untestedApi('untested_api'),
  testTampering('test_tampering');

  const EnforcedCheck(this.id);

  final String id;

  static EnforcedCheck? byId(String id) =>
      values.where((check) => check.id == id).firstOrNull;
}

/// Project enforcement policy (`enforce:` in `ritual.yaml`).
class EnforcementConfig {
  const EnforcementConfig({
    this.preset = EnforcementPreset.standard,
    this.overrides = const {},
  });

  final EnforcementPreset preset;
  final Map<EnforcedCheck, EnforcementLevel> overrides;

  /// True when matching the default (`standard` with no per-check overrides).
  bool get isDefault =>
      preset == EnforcementPreset.standard && overrides.isEmpty;

  /// Effective enforcement level for [check].
  EnforcementLevel levelFor(EnforcedCheck check) =>
      overrides[check] ?? _presetDefault(preset, check);

  Map<String, Object?> toJson() => {
    'preset': preset.id,
    for (final MapEntry(:key, :value) in overrides.entries) key.id: value.id,
  };
}

EnforcementLevel _presetDefault(
  EnforcementPreset preset,
  EnforcedCheck check,
) => switch (preset) {
  EnforcementPreset.strict => EnforcementLevel.block,
  EnforcementPreset.relaxed =>
    check == EnforcedCheck.qualitySoft
        ? EnforcementLevel.off
        : EnforcementLevel.warn,
  EnforcementPreset.standard => switch (check) {
    EnforcedCheck.testTampering ||
    EnforcedCheck.rawWidget ||
    EnforcedCheck.quality => EnforcementLevel.block,
    _ => EnforcementLevel.warn,
  },
};

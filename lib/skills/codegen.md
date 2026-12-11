---
name: codegen
applies_when: {dependency: build_runner}
stages: [plan, implement, repair]
prevents: "Hand-edited *.g.dart or *.freezed.dart files, freezed classes missing abstract or sealed plus the mixin, missing part directives, and stale generated code"
max_tokens: 800
---
# Code generation

- **Never edit generated files** (`*.g.dart`, `*.freezed.dart`, `*.gr.dart`, `*.mocks.dart`).
  Change the source and let the build regenerate them. Ritual's guard gate fails a run that
  touches a generated file without its source.
- **Ritual runs the build.** The codegen gate runs `dart run build_runner build` when a changed
  file has a `part` directive to generated code. Write the source correctly; don't paste
  generated code to make the analyzer quiet.
- **freezed (3.x and later).** Data classes are `abstract class User with _$User` (or
  `sealed class` for unions), with `const factory User({required String id}) = _User;`.
  Add `part 'user.freezed.dart';` and, for JSON, `part 'user.g.dart';` plus
  `factory User.fromJson(Map<String, dynamic> json) => _$UserFromJson(json);`.
  Switch over sealed unions with patterns; `when`/`map` are gone.
- **json_serializable.** `@JsonSerializable()` on the class, `part 'x.g.dart';`,
  `fromJson`/`toJson` delegating to the generated functions; rename fields with
  `@JsonKey(name: 'snake_case')` rather than renaming the Dart field.
- **Riverpod generator.** `@riverpod` functions and classes need `part 'x.g.dart';`; the
  provider name is generated (`userRepositoryProvider`), so don't declare it by hand.
- **Part directives** use the file's own name: `part 'profile.freezed.dart';` in `profile.dart`.

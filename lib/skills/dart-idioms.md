---
name: dart-idioms
stages: [plan, implement, repair, review]
prevents: "Java-style Dart: needless classes and getters, nullable fields by default, `!` to silence null safety, and is-checks with casts where a switch pattern or sealed class fits"
max_tokens: 900
---
# Dart idioms

- **Model closed sets with types.** A fixed set of values is an `enum` (enums carry fields and
  methods). A fixed set of shapes is a `sealed class` with subclasses; `switch` over it is
  exhaustive, so a new case breaks the build instead of falling through.
- **Records for small groupings** that need no behavior: `({int id, String name})`. Return
  several values as a record rather than an out-parameter or a one-off class.
- **Patterns over casts.** `if (json case {'id': final int id})`, `switch (value) { final String
  text => ..., _ => ... }`. Avoid `is` followed by `as`.
- **Null safety is information.** Make a field nullable only when absence is a real state. Do not
  use `!` to quiet the analyzer; check (`if (x case final value?)`) or restructure. `late` only
  when initialization is guaranteed before first read.
- **No needless classes.** A top-level function is fine; a class with one static method is not.
  No getters/setters that only wrap a field: use a `final` field.
- **Immutability by default.** `final` locals and fields, `const` constructors when every field
  is final, unmodifiable collections at API boundaries.
- **Collections are expressions.** Collection `if`/`for`/spread (and `?element` on Dart 3.8+),
  `.where`/`.map` only when clearer than a literal.
- **Async.** `await` every future you start, or mark it `unawaited` on purpose. Use
  `Future.wait` for independent work. Never block on `sleep` in async code.
- **Errors.** Throw `Exception` subclasses for expected failures callers handle, `Error` for bugs.
  Catch specific types; never swallow with an empty `catch`.
- **Names.** Lower camel case for members, upper camel case for types, `lower_snake_case.dart`
  files. Names say what, not how (`activeUsers`, not `filteredList`).
- **Imports.** Match the project's import lint (package imports `package:app/...` unless
  `prefer_relative_imports` is enabled); no unused imports.

---
name: riverpod-3
applies_when: {dependencies: [flutter_riverpod, hooks_riverpod, riverpod], version: ">=3.0.0 <4.0.0", framework: riverpod}
stages: [plan, implement, repair, review]
prevents: "Mixing legacy StateNotifier with Notifier, ref.read in build, missing autoDispose for screen-scoped state, and using ref after an await without checking ref.mounted"
max_tokens: 1000
---
# Riverpod 3

- **Notifier family only.** New state is a `Notifier`/`AsyncNotifier` (or `@riverpod` class
  with codegen). `StateNotifier`, `StateProvider` and `ChangeNotifierProvider` live in
  `package:flutter_riverpod/legacy.dart`: don't add new ones; follow the project if it already
  uses them.
- **Follow the project's style.** If providers are `@riverpod`-annotated with `part '*.g.dart'`,
  write new ones the same way; if they are declared by hand, do that.
- **watch in build, read in callbacks.** `ref.watch(provider)` inside `build` (widget or
  notifier) so it rebuilds; `ref.read(provider.notifier).doThing()` inside `onPressed`.
  Never `ref.read` in a widget's `build` to get a value.
- **Lifetime.** State scoped to a screen must be disposed with it: generated providers are
  auto-dispose by default; hand-written ones use `.autoDispose` unless they are app-wide.
- **Async gaps.** After `await` inside a notifier method, check `ref.mounted` before touching
  `state`. Expose loading and errors through `AsyncValue` (`AsyncValue.guard`) instead of try/catch
  that hides errors.
- **Render AsyncValue completely.** `switch (asyncValue) { AsyncData(:final value) => ...,
  AsyncError(:final error) => ..., _ => loading }` so every state has UI.
- **Families for parameters.** A provider that depends on an id is a family (generated:
  a parameter on the function or `build`); don't stash the id in another provider.
- **Dependencies through ref.** Repositories are providers; notifiers get them with
  `ref.watch(repositoryProvider)`. Tests override them in `ProviderScope(overrides: [...])`
  or `ProviderContainer` with a fake.
- **No side effects in build.** Navigation and snackbars after a state change go in
  `ref.listen` inside `build`, not inline.

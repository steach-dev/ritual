---
name: riverpod-2
applies_when: {dependencies: [flutter_riverpod, hooks_riverpod, riverpod], version: ">=2.0.0 <3.0.0", framework: riverpod}
stages: [plan, implement, repair, review]
prevents: "Using Riverpod 3 APIs (ref.mounted, Notifier.ref changes) in a 2.x app, ref.watch inside callbacks, missing autoDispose, and StateProvider sprawl"
max_tokens: 900
---
# Riverpod 2

- **Stay on Riverpod 2 APIs.** Do not use Riverpod 3-only APIs such as `ref.mounted` or v3
  mutation syntax. Guard async completions by tracking disposal with `ref.onDispose(() => disposed = true)`.
- **Prefer `Notifier` / `AsyncNotifier`.** Write new state as `Notifier`/`AsyncNotifier` (or
  `@riverpod` functions/classes when `riverpod_generator` is in use). Match existing `StateNotifier`
  only if the surrounding feature already uses it.
- **watch in build, read in callbacks.** Call `ref.watch(provider)` inside `build` (widgets and
  notifiers) and `ref.read(provider.notifier)` inside event handlers (`onPressed`, `onTap`). Never
  call `ref.watch` inside callbacks or `initState`.
- **Auto-dispose screen state.** Use `.autoDispose` (or generated `@riverpod` without
  `keepAlive: true`) for screen-scoped state so navigating away frees resources.
- **Handle `AsyncValue` exhaustively.** Use `.when(data:, loading:, error:)` or pattern matching
  on `AsyncData`/`AsyncError`/`AsyncLoading` so every state renders cleanly.
- **Test with `ProviderContainer` / `ProviderScope`.** Override repository providers in
  `ProviderScope(overrides: [...])` and call `addTearDown(container.dispose)` in unit tests.

---
name: di-get-it
applies_when: {dependencies: [get_it, injectable]}
stages: [plan, implement, repair, review]
prevents: "Calling GetIt.I<T>() inside build(), duplicate registration crashes in tests, leaky singletons, and hand-editing *.config.dart"
max_tokens: 800
---
# GetIt & Injectable

- **Never resolve inside `build()`.** Inject dependencies via widget constructors or state
  controllers (Bloc/Cubit/ViewModel) created outside `build()`, not `GetIt.I<Repo>()` scattered
  across widget trees.
- **Choose the right lifetime.** Use `registerLazySingleton` for stateless services/repositories,
  `registerFactory` for per-screen controllers/cubits, and `registerSingleton` only for pre-warmed
  dependencies.
- **Injectable codegen.** When `injectable` is used, annotate classes (`@lazySingleton`,
  `@injectable`, `@singleton`) and rerun `build_runner` instead of hand-editing `*.config.dart`.
- **Dispose registered resources.** Provide a `dispose:` callback (or `@disposeMethod`) for
  singletons holding streams, clients, or controllers.
- **Isolate tests.** Always call `await GetIt.I.reset()` in `setUp` / `tearDown` and register
  fakes before pumping widgets so test files never collide (especially under G8 UI sweeps).

---
name: bloc-9
applies_when: {dependencies: [flutter_bloc, bloc], version: ">=8.0.0 <10.0.0", framework: bloc}
stages: [plan, implement, repair, review]
prevents: "Business logic in widgets, emitting after close or after an await without care, mutable state objects, and blocs created in build so they reset on rebuild"
max_tokens: 1000
---
# Bloc 9

- **Cubit for simple, Bloc for events.** Methods on a `Cubit` when there's no need to trace or
  transform events; a `Bloc` with `on<Event>((event, emit) async {...})` when there is.
  Follow what the feature already uses.
- **Immutable states.** States are `final` classes or sealed hierarchies with value equality
  (`Equatable` or overridden `==`), updated with `copyWith`. Never mutate a list held in state;
  emit a new one.
- **Logic lives in the bloc.** Widgets dispatch events or call cubit methods and render state.
  No repository calls from widgets.
- **Async handlers.** Await the work inside the handler; use `emit.forEach`/`emit.onEach` for
  streams. A handler must not `emit` after it completed; in cubits check `isClosed` after an
  `await` before `emit`.
- **Provide once, above.** `BlocProvider(create: (_) => ProfileCubit(repo))` at the route or
  feature root, not inside a widget that rebuilds. Use `BlocProvider.value` only to pass an
  existing instance down.
- **Read vs watch.** `context.read<ProfileCubit>()` in callbacks; `BlocBuilder`,
  `BlocSelector` or `context.watch`/`context.select` to rebuild. Narrow rebuilds with
  `buildWhen` or `select`.
- **Side effects in listeners.** Navigation, dialogs and snackbars go in `BlocListener`
  (`listenWhen` to filter), never in `BlocBuilder.builder`.
- **Tests.** Unit-test blocs with the project's pattern (`bloc_test`'s `blocTest` if present):
  seed, act, expect the emitted states in order. Widget tests provide a bloc with a fake
  repository.

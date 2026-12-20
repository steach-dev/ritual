---
name: flutter-mvvm
applies_when: {dependency: provider, framework: provider}
stages: [plan, implement, repair, review]
prevents: "Calling context.watch inside callbacks, leaking ChangeNotifier listeners, calling notifyListeners after dispose, and stuffing business logic into StatefulWidgets"
max_tokens: 800
---
# Provider & Flutter MVVM

- **Separate View and ViewModel.** Keep UI widgets stateless (or minimal animation state) and put
  screen state and repository calls in a `ChangeNotifier` ViewModel.
- **watch in build, read in callbacks.** Use `context.watch<T>()` / `context.select<T, R>()` (or
  `ListenableBuilder`) inside `build()`, and `context.read<T>()` inside `onPressed` / callbacks.
  Never call `context.watch` in event handlers or `initState`.
- **Scope rebuilds with `select`.** Prefer `context.select<Vm, String>((vm) => vm.title)` over
  watching the whole ViewModel when only one field drives a subtree.
- **Disposal discipline.** Dispose owned `ChangeNotifier`s (or let `ChangeNotifierProvider` own
  them — never pass an already-created instance to `create:` if another owner disposes it) and
  guard async `notifyListeners()` calls against post-dispose invocation.
- **Inject dependencies via constructors.** ViewModels take repositories/services through
  constructor parameters so unit tests instantiate them directly with fakes.

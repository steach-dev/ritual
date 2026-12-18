---
name: flutter-testing
applies_when: {flutter: true}
stages: [plan, implement, repair]
prevents: "Widget tests that never settle or hang on pumpAndSettle, find widgets by brittle text or index, mock what a fake should replace, or aren't named after the criterion they prove"
max_tokens: 1000
---
# Flutter testing

- **Name tests after the criterion.** A test proving acceptance criterion A1 starts with
  `A1: ` (`testWidgets('A1: tapping the avatar opens the picker', ...)`). Ritual maps criteria to
  evidence by this prefix, in test files the change touches; a criterion without such a test
  fails the contract gate.
- **One behavior per test.** Arrange, act, assert one outcome. Put shared setup in a helper
  that pumps the widget.
- **Pump the real tree.** Wrap the widget in what the app provides: `MaterialApp` (or the
  project's app shell and theme), providers or `ProviderScope`/`BlocProvider` with test values.
- **Pumping.** `await tester.pump()` after a tap to rebuild; `pump(duration)` to advance an
  animation; `pumpAndSettle()` only when animations end (it times out on progress indicators
  and repeating animations).
- **Finders.** Prefer `find.byType`, `find.byKey(const ValueKey('...'))`, `find.byTooltip`,
  `find.bySemanticsLabel`. Use `find.text` for user-visible copy you are asserting, not to
  locate controls. Never find by index into a list of widgets.
- **Fakes over mocks.** Implement the repository interface with an in-memory fake that returns
  canned data or throws; mock only to verify an interaction that is the behavior itself.
- **Cover the states.** Loading, empty, error and content each get a test when the criterion
  is about the screen.
- **Don't fix the surface size.** Ritual's sweep reruns widget tests at several sizes and text
  scales; a test that sets `physicalSize` itself defeats it.
- **No real I/O or timers.** No network, no `sleep`, no `DateTime.now()` in assertions: inject a
  clock or fake.
- **Goldens** only when the project already has them; follow its folder and naming.

---
name: flutter-widgets
applies_when: {flutter: true}
stages: [implement, repair, review]
prevents: "Build methods that do work (I/O, creating controllers), widget-returning helper methods instead of widgets, missing const, and keys missing from reorderable lists"
max_tokens: 900
---
# Flutter widgets

- **`build` is pure and cheap.** No network, file or database calls, no controller creation,
  no `setState`. It may run every frame. Start work in `initState`, a state-management
  provider, or an event handler.
- **Split by widget, not by method.** Extract `class _Header extends StatelessWidget` instead
  of `Widget _buildHeader()`: widgets get their own element, rebuild independently, can be
  `const`, and show up in the inspector.
- **`const` everywhere it compiles.** Const constructors on your widgets, `const` at call sites.
  It skips rebuilds of unchanged subtrees.
- **Stateless first.** Use `StatefulWidget` only for state owned by the widget (animation and text
  controllers, focus nodes, scroll position). Dispose every controller in `dispose`.
- **Lifecycle.** Read inherited widgets (`Theme.of`, `MediaQuery.sizeOf`) in `build` or
  `didChangeDependencies`, not `initState`. After an `await` in a `State`, check `mounted`
  before using `context` or calling `setState`.
- **Keys.** Give items in lists that reorder, insert or delete a `ValueKey` of their id.
  Don't add keys elsewhere without a reason.
- **Layout.** `Row`/`Column` children that can grow get `Expanded`/`Flexible`; long lists use
  `ListView.builder`; never put an unbounded scrollable inside another without constraints.
  Prefer `SizedBox`/`Padding` over `Container` when only one property is used.
- **Small public API.** Required named parameters for what the widget needs, callbacks
  (`ValueChanged<T>`, `VoidCallback`) for what it reports. Don't pass `BuildContext` around.

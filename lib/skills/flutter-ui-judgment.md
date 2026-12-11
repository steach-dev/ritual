---
name: flutter-ui-judgment
applies_when: {flutter: true}
stages: [plan, implement, repair, review]
prevents: "UI that ignores the theme and the project's design system, has no loading, empty or error state, and breaks on narrow screens or large text"
max_tokens: 1000
---
# Flutter UI judgment

- **Use what the project has.** If the context lists design-system components (for example
  `AppButton` wrapping `FilledButton`), use them, never the raw widget they wrap. Colors come
  from `Theme.of(context).colorScheme` or the design-system tokens, text from `textTheme` or
  tokens, never literals like `Color(0xFF...)` or `fontSize: 14`. Ritual's style gate flags
  these.
- **Spacing is a scale.** Reuse the spacing constants the project has; otherwise keep to
  multiples of 4 (8, 12, 16, 24). Don't invent one-off values.
- **Every async screen has four states:** loading, empty, error (with a retry), and content.
  Write them all; the error state says what happened in plain words.
- **Responsive by default.** Ritual's sweep reruns your widget tests at 360x640 with text scale
  2.0 and on desktop sizes; overflow fails the run. Let text wrap (`Flexible`, `Expanded`),
  avoid fixed widths and heights around text, use `LayoutBuilder` or `MediaQuery.sizeOf(context)`
  for breakpoints, and scroll content that can exceed the screen. Respect `SafeArea`.
- **Accessible by default.** Tap targets at least 48x48. Icon-only buttons get a `tooltip` or a
  `Semantics` label. Text contrast meets the theme's on-colors; don't put grey text on
  colored surfaces.
- **Adaptive, not identical.** Use the platform-aware variants the project already uses
  (`Switch.adaptive`, dialogs) rather than forcing one platform's look everywhere.
- **Feedback.** Disable buttons while their action runs; confirm destructive actions; show
  results with the project's snackbar or toast pattern.
- **Match the neighbors.** Before adding a screen, read one existing screen and copy its
  structure (scaffold, app bar, padding, list style).

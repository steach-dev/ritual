---
name: forui
applies_when: {dependency: forui, framework: forui}
stages: [plan, implement, repair, review]
prevents: "Mixing raw Material buttons/inputs with Forui widgets, hardcoding colors instead of context.theme.colors, and omitting FTheme in widget tests"
max_tokens: 800
---
# Forui Design System

- **Use Forui components first.** Prefer `FButton`, `FCard`, `FTextField`, `FDialog`, `FScaffold`,
  `FHeader`, and `FBottomNavigationBar` over raw Material widgets (`ElevatedButton`, `Card`,
  `TextField`) so typography, focus rings, and spacing stay consistent.
- **Read styles from `context.theme`.** Use `context.theme.colors` and `context.theme.typography`
  instead of hardcoded `Color(...)` or `TextStyle(fontSize: ...)`.
- **Customize via `FThemeData` / `copyWith`.** Extend component styles through theme overrides
  rather than ad-hoc wrapper `Container`s.
- **Dispose Forui controllers.** Dispose `FTabController`, `FSelectController`, `FPopoverController`,
  and `FAccordionController` in `State.dispose()`.
- **Wrap widget tests in `FTheme`.** Pump test trees inside `MaterialApp` + `FTheme(data: ...)`
  so G6 and G8 sweeps render with real theme styles and contrast.

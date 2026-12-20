---
name: shad
applies_when: {dependencies: [shad, shadcn_ui], framework: shad}
stages: [plan, implement, repair, review]
prevents: "Mixing raw Material controls with Shad widgets, hardcoding colors instead of ShadTheme.of(context).colorScheme, and omitting ShadApp/ShadTheme in widget tests"
max_tokens: 800
---
# Shad (shadcn_ui) Design System

- **Use Shad components first.** Prefer `ShadButton`, `ShadInput`, `ShadCard`, `ShadSelect`,
  `ShadDialog`, and `ShadToast` over raw Material widgets (`FilledButton`, `TextField`, `Card`)
  so spacing, borders, and focus states match the design system.
- **Use `ShadTheme.of(context)`.** Pull colors from `ShadTheme.of(context).colorScheme` and text
  styles from `ShadTheme.of(context).textTheme` instead of literal `Color(...)` or `fontSize`.
- **Use `ShadForm` & `ShadInputFormField` for forms.** Validate through form fields and dispose
  any owned controllers in `State.dispose()`.
- **Wrap widget tests in `ShadApp` or `ShadTheme`.** Pump test trees inside `ShadApp` (or
  `MaterialApp` + `ShadTheme`) so every widget resolves tokens cleanly under G6 and G8 sweeps.

---
name: mix
applies_when: {dependency: mix, framework: mix}
stages: [plan, implement, repair, review]
prevents: "Hardcoding Color/TextStyle literals instead of Mix tokens, mixing raw Material BoxDecoration with Mix BoxStyler, and bypassing MixScope"
max_tokens: 800
---
# Mix Design System

- **Use tokens, never literal values.** Reference project `ColorToken`, `TextStyleToken`,
  `SpaceToken`, and `RadiusToken` values (e.g. `brandPrimary()`) instead of raw `Color(0x...)` or
  hardcoded font sizes.
- **Compose with Mix stylers.** Build styled containers and text using `Box` / `StyledText` /
  `PressableBox` and `BoxStyler` / `TextStyler` rather than wrapping Mix components in raw
  `Container(decoration: BoxDecoration(...))`.
- **Use variants for interactive states.** Model hover, pressed, disabled, and focused states
  with Mix variants (`onHovered`, `onPressed`, `onDisabled`) instead of manual `StatefulWidget`
  hover booleans.
- **Keep tokens centralized.** Define new tokens in the project's token files (`ui.design_system.tokens`
  / `lib/theme/`) and register them in `MixScope` so light/dark themes switch cleanly.
- **Widget tests wrap with `MixScope`.** Pump test widgets inside the app's `MixScope` helper so
  every token resolves during G6 and G8 sweeps.

---
title: Use a design system
description: Teach agents your widgets and tokens, warn on raw Material widgets and hardcoded colors, and exempt theme files.
sidebar:
  label: Use a design system
  order: 2
---

When a Flutter project has a design system, Ritual indexes its widgets and tokens, feeds them to
agents via `ritual_conventions` and `ritual_context`, and checks new lines in G10 (`reuse`) and
G11 (`style`).

## Automatic detection

`ritual init` automatically looks for:

1. **In-house design systems** (local packages or `lib/` folders named `ui`, `ui_kit`, `design`,
   `design_system`, `ds`, `components`, or `*_ui` / `*_ui_kit` / `*_design_system` / `*_ds`
   containing widgets).
2. **Third-party design packages** (`mix`, `forui`, `shad` / `shadcn_ui`, `shadcn_flutter`,
   `moon_design`, `fluent_ui`, `macos_ui`).

## Configuring `ritual.yaml`

```yaml
ui:
  theme_files:
    - "lib/theme/**"
  design_system:
    package: app_ui            # optional if in-house under lib/
    components:
      - "packages/app_ui/lib/src/widgets/**"
    tokens:
      - "packages/app_ui/lib/src/tokens/**"
```

## What G10 and G11 check

- **G10 `reuse` (warn):** flags new public widgets or classes whose names match existing symbols
  (ranking design-system components first) or that re-wrap a widget your design system already
  wraps (e.g., creating another wrapper around `FilledButton` when `AppButton` already wraps it).
- **G11 `style` (warn):** on newly added lines outside `ui.theme_files` and the design system
  itself, warns on:
  - Hardcoded colors (`Colors.blue`, `Color(0xFF...)`, `Color.fromARGB(...)`). Neutral layout
    constants (`Colors.transparent`, `Colors.white`, `Colors.black`) and combinators (`Color.lerp`,
    `Color.alphaBlend`) are allowed.
  - Hardcoded `TextStyle(fontSize: 16)` literals instead of `Theme.of(context).textTheme`.
  - Raw framework widgets directly wrapped by a design-system component (generic layout primitives
    like `Container`, `Row`, `Column`, `Padding`, `Center`, `SizedBox`, and `Scaffold` are never
    flagged as raw widgets).

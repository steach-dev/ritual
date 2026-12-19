---
title: Enforce layer rules
description: Stop presentation from importing data, or domain from importing Flutter, with G5 layers.
sidebar:
  label: Enforce layer rules
  order: 1
---

The `layers` gate (G5) checks imports of every changed Dart file against the `layers:` rules in
`ritual.yaml`.

## Automatic detection

If your repo uses feature-first clean architecture (`lib/features/*/presentation`, `domain`,
`data`, `lib/core`), `ritual init` proposes these rules automatically and reports any existing
imports that violate them:

```yaml
layers:
  - name: presentation
    paths: ["lib/features/*/presentation/**"]
    may_import: [domain, core]
  - name: domain
    paths: ["lib/features/*/domain/**"]
    may_import: [core]
  - name: data
    paths: ["lib/features/*/data/**"]
    may_import: [domain, core]
  - name: core
    paths: ["lib/core/**"]
    may_import: []
```

## Custom layouts

Add or edit entries under `layers:` in `ritual.yaml` for any folder structure:

```yaml
layers:
  - name: ui
    paths: ["lib/ui/**", "lib/screens/**"]
    may_import: [state, shared]
  - name: state
    paths: ["lib/state/**"]
    may_import: [services, shared]
  - name: services
    paths: ["lib/services/**"]
    may_import: [shared]
  - name: shared
    paths: ["lib/shared/**"]
    may_import: []
```

## Rules of thumb

- A file always may import files in its **own** layer and external pub packages.
- Files that match **no** layer glob are unchecked.
- Relative imports and `package:<your_app>/...` imports are resolved identically.
- G5 checks all imports of any **changed** file, so touching a legacy file with an existing
  cross-layer import requires cleaning up that import or omitting that folder from `paths`.
- Connected agents read `layers` automatically through `ritual_conventions` and `ritual_context`.

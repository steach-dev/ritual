---
title: How to make agents use your design system
description: "Point agents at your components and tokens, and get warnings for literal styles."
sidebar:
  label: Use your design system
  order: 8
---

For a Flutter project with its own components or a UI package.

1. Run `ritual init`. It looks for a design system, such as a local package, a `lib/` folder of
   components, or a package like `forui` or `shadcn_ui`, and asks whether agents should use it.

2. To set it by hand, add to `ritual.yaml`:

   ```yaml
   ui:
     design_system:
       components: ["lib/design/components/**"]
       tokens: ["lib/design/tokens/**"]
     theme_files: ["lib/theme/**"]
   ```

   For a published or local package, add `package: <name>`.

3. Check what agents will be told:

   ```bash
   ritual context "Add a settings screen"
   ```

With this set:

- your components are listed first as things to reuse;
- the `style` gate warns about literal colors and font sizes, and about widgets your components
  already wrap. Files in `theme_files` are exempt.

Both warn and do not block. Read the warnings in the gate output or the bundle.

---
title: How to enforce layer rules
description: "Fail any change that imports across your architecture layers."
sidebar:
  label: Enforce layer rules
  order: 7
---

Layer rules stop a change from importing code it should not depend on.

1. Add the layers to `ritual.yaml`. Each names its files and the layers it may import:

   ```yaml
   layers:
     - name: domain
       paths: ["lib/domain/**"]
       may_import: []
     - name: data
       paths: ["lib/data/**"]
       may_import: ["domain"]
   ```

2. Run the gates:

   ```bash
   ritual verify
   ```

   A forbidden import in a changed file fails:

   ```text ins=/\bpass(ed)?\b/ del=/\b(fail|FAILED|BLOCKED)\b/
   GATE layers FAILED (1)
   - domain → data: lib/domain/use.dart imports lib/data/store.dart (domain may import: nothing)
   ```

3. To fix it, move the code, or depend on an interface in the layer you are allowed to import.

If your project uses `lib/features/*/{presentation,domain,data}` and `lib/core`, `ritual init`
proposes these rules and lists the imports that already break them.

The gate judges every import of a changed file, including ones that broke a rule before your
change.

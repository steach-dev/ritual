---
title: "How to write a contract"
description: "Draft, edit, check and run a task contract."
sidebar:
  label: Write a contract
  order: 2
---

1. Create a draft:

   ```bash
   ritual task new avatar "Add an avatar to the profile screen"
   ```

   To have your agent ask you the questions and write it, add `--agent`. It starts the agent
   named by `runner.kind` in `ritual.yaml`.

2. Edit `.ritual/tasks/avatar/contract.yaml`:

   - Write each acceptance criterion as one result you can observe.
   - Prefer `unit_test`, `widget_test` or a probe over `review`.
   - Set `scope.allow` to the narrowest folders that can hold the change.
   - For a screen, name its widgets in `ui_targets`.

3. Check it, and repeat until it is valid:

   ```bash
   ritual task check avatar
   ```

4. Run it:

   ```bash
   ritual run avatar
   ```

Every key is listed in the [contract reference](/reference/contract/).

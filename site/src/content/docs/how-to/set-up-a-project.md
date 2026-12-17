---
title: "How to set up an existing project"
sidebar:
  label: Set up a project
  order: 1
---

You need the project in a git repository with its packages resolved.

1. Check that Ritual can read the project:

   ```bash
   ritual doctor
   ```

   Fix anything listed under `problems`.

2. Write the settings and answer the questions:

   ```bash
   ritual init
   ```

3. If `init` lists imports that already break its layer rules, either do not enforce the rules,
   or edit `layers` in [ritual.yaml](/ritual/reference/ritual-yaml/).

4. Run the gates once on a clean checkout, then commit `ritual.yaml`:

   ```bash
   ritual verify
   ```

If you use Claude Code, accept the question about `.claude/skills/ritual-intake` and `.mcp.json`.

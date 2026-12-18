---
title: "How to set up an existing project"
description: "Check the toolchain, write ritual.yaml and run the gates once."
sidebar:
  label: Set up a project
  order: 1
---

You need the project in a git repository, with `dart pub get` (or `flutter pub get`) run in it.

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
   or edit `layers` in [ritual.yaml](/reference/ritual-yaml/).

4. Run the gates once on a clean checkout, then commit `ritual.yaml`:

   ```bash
   ritual verify
   ```

The last question sets up your coding agent: answer `claude`, `codex`, `antigravity` or `cursor`.
See [connect your agent](/how-to/connect-your-agent/) for the files each one gets.

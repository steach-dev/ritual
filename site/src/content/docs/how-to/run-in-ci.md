---
title: Run Ritual in CI
description: Run read-only ritual verify in GitHub Actions against the pull request base commit.
sidebar:
  label: Run in CI
  order: 5
---

`ritual verify` is read-only by default, makes no LLM calls, and exits `1` when any blocking gate
fails — making it straightforward to run on pull requests.

## GitHub Actions (composite action)

Use Ritual's built-in GitHub Action (`action.yml`) for one-step PR verification with inline
`::error` / `::warning` annotations, a `$GITHUB_STEP_SUMMARY` gate table, and a sticky PR comment:

```yaml
name: Ritual verify

on:
  pull_request:

permissions:
  contents: read
  pull-requests: write

jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          # Full history so Ritual can diff against the PR base commit.
          fetch-depth: 0

      - uses: subosito/flutter-action@v2
        with:
          channel: stable
          cache: true

      - name: Resolve dependencies
        run: flutter pub get # or: dart pub get

      - uses: steach-dev/ritual@main
        with:
          # Optional: package: app_ui
          # Optional: fail-on-warn: 'true'
          comment: 'true'
```

## Manual CLI invocation

You can also invoke `ritual verify` directly in any CI system:

```bash
ritual verify --base origin/$BASE_REF --markdown --github-annotations
```

## Notes for CI

- **Full git history:** `fetch-depth: 0` ensures `origin/<base_ref>` is available for diffing and
  analyzer/test baselining.
- **No file mutations:** `ritual verify` runs read-only without `--fix`.
- **Workspace / Melos filtering:** pass `--package <name>` to verify a single workspace member.
- **Tech-debt ratchet:** run `ritual audit --json` (or `--fail-on-debt`) on scheduled jobs to track
  and burn down pre-existing layer, rule, style, quality, and test debt.
- **Machine output:** pass `--json` if you want to parse individual gate verdicts in a follow-up
  step, or `--fail-on-warn` to treat warnings as CI failures.
- **Linux vs macOS vs Windows:** G12 (`live`) runs on macOS only and skips cleanly on Linux and
  Windows. Every other gate (including G8 Flutter responsive sweep) runs across all three OSes.

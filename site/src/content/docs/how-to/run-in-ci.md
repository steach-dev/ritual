---
title: Run Ritual in CI
description: Run read-only ritual verify in GitHub Actions against the pull request base commit.
sidebar:
  label: Run in CI
  order: 5
---

`ritual verify` is read-only by default, makes no LLM calls, and exits `1` when any blocking gate
fails — making it straightforward to run on pull requests.

## GitHub Actions example

```yaml
name: Ritual verify

on:
  pull_request:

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

      - name: Install Ritual
        run: |
          dart pub global activate ritual_cli
          echo "$HOME/.pub-cache/bin" >> "$GITHUB_PATH"

      - name: Resolve dependencies
        run: flutter pub get # or: dart pub get

      - name: Verify changes
        run: ritual verify --base origin/${{ github.base_ref }}
```

## Notes for CI

- **Full git history:** `fetch-depth: 0` ensures `origin/<base_ref>` is available for diffing and
  analyzer/test baselining.
- **No file mutations:** `ritual verify` runs read-only without `--fix`.
- **Machine output:** pass `--json` if you want to parse individual gate verdicts in a follow-up
  step.
- **Linux vs macOS:** G12 (`live`) runs on macOS only and skips cleanly on `ubuntu-latest`. Every
  other gate (including G8 Flutter responsive sweep) runs on Linux.

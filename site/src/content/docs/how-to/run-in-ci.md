---
title: How to run the gates in CI
description: "Run ritual verify on every pull request with GitHub Actions."
sidebar:
  label: Run the gates in CI
  order: 6
---

`ritual verify` calls no model, so it can check every pull request.

Commit `ritual.yaml`, then measure the change against where the branch left the target:

```yaml
name: ritual
on: pull_request

jobs:
  verify:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0
      - uses: subosito/flutter-action@v2
        with:
          channel: stable
      - run: dart pub global activate ritual_cli
      - run: echo "$HOME/.pub-cache/bin" >> "$GITHUB_PATH"
      - run: flutter pub get
      - run: ritual verify --base "$(git merge-base origin/${{ github.base_ref }} HEAD)"
```

- For a pure Dart project, use `dart-lang/setup-dart` and `dart pub get`.
- `fetch-depth: 0` is needed: Ritual checks out the base commit to know which analyzer findings and
  test failures were already there.
- The job fails when a blocking gate fails.

The `verify` command with a merge base has been run locally. This workflow file has not been run on
GitHub Actions.

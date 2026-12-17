# Contributing

Bugs and ideas go in GitHub Issues. Security problems go through [SECURITY.md](SECURITY.md).

## Set up

You need git, Dart 3.14 or later and Flutter.

```bash
dart pub global activate dart_frog_cli
./init.sh
```

It gets packages for Ritual and its fixtures, then checks format, analysis, metric limits and tests. It must pass before
a pull request.

## Change the code

- One change per pull request, with a test that fails without it.
- Tests are written Given-When-Then; the rules are in [AGENTS.md](AGENTS.md).
- Never edit generated files by hand.
- Expected outputs are golden files. Refresh them with `UPDATE_GOLDENS=1 dart test` and read
  the diff.
- Documentation follows [doc/WRITING.md](doc/WRITING.md).

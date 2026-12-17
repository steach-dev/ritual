---
title: "Gates"
sidebar:
  order: 4
---

Gates run in this order. When a blocking gate fails, the later ones are skipped. Each ends as
`pass`, `fail`, `warn` or `skip`.

| Gate | Name | Blocks | Fails or warns when | Skips when |
|---|---|---|---|---|
| G0 | `guard` | yes | A generated file changed without its source; a file is outside the contract's scope; a dependency or `pubspec.lock` changed although the contract denies it. | |
| G1 | `codegen` | yes | Code generation fails; a Serverpod table model changed without a new migration. | No code generation, or no change touches it. |
| G2 | `format` | no | Warns after formatting changed files with `dart format`. | No changed Dart files. |
| G3 | `fix` | no | Warns after applying `dart fix` to changed files. | No changed Dart files. |
| G4 | `analyze` | yes | The change adds analyzer errors or warnings, or uses deprecated API on new lines. | |
| G5 | `layers` | yes | A changed file imports a layer it may not. | No layers configured. |
| G6 | `tests` | yes | A test fails. A test that passes on rerun is flaky, and one that fails the same way on the base commit was already broken: both only warn. | No `test/` folder. |
| G7 | `contract` | yes | A test-verified criterion has no test, or its test failed. | No such criteria, or tests did not run. |
| G8 | `sweep` | yes | A widget test overflows or breaks a tap-target, label or contrast guideline on a sweep surface. | Not Flutter, no `ui_targets`, or no test covers them. |
| G9 | `probes` | yes | A command or HTTP probe does not match; the server log shows an uncaught error. | No probes. |
| G10 | `reuse` | no | Warns when a new public declaration looks like an existing one. | |
| G11 | `style` | no | Warns on literal colors or font sizes, or widgets the design system wraps. | Not Flutter. |
| G12 | `live` | yes | The running app reports a runtime error. | Not Flutter, no `ui_targets`, no `macos/` folder, or the host is not macOS. |

## Limits

- G6 compares failure messages with paths and numbers ignored. A message that changes on every run
  for another reason still blocks. A suite that does not load always blocks.
- In a Serverpod server, G6 also runs the tests of the sibling `_client` and `_flutter` packages.
- G5 judges every import of a changed file, including ones that broke a rule before the change.
- G1 decides from `part` and `import` lines. A builder that scans annotations across the project
  may not trigger it.
- G9 serves Jaspr in server mode only.
- Command probes have no timeout.

## G0 guard

Checks the shape of the change before anything runs: generated files, task scope and
dependencies. Scope and dependency checks need `--task`.

```text
GATE guard FAILED (1)
- NOTES.md: outside the task scope (lib/**, test/**, example/**)
```

**Fix:** revert the file, or widen `scope.allow`.

## G1 codegen

Runs `dart_frog build`, `serverpod generate`, `build_runner build` or your `codegen.command` when
the change touches generated code.

**Fix:** read the builder's error block in the output.

## G2 format and G3 fix

Apply `dart format` and `dart fix` to changed files, then report what they rewrote. They never
block. Review the rewritten files before committing.

## G4 analyze

Compares analyzer results with the base commit, so only what the change adds counts. A deprecated
API on a new line counts at any severity.

**Fix:** resolve the listed findings.

## G5 layers

```text
GATE layers FAILED (1)
- domain → data: lib/domain/use.dart imports lib/data/store.dart (domain may import: nothing)
```

**Fix:** move the code or depend on an allowed layer. See
[enforce layer rules](/ritual/how-to/enforce-layer-rules/).

## G6 tests

Runs the tests affected by the change, then the full suite. Failing tests are rerun by name.

```text
GATE tests FAILED (1 of 2 tests, affected tests)
- test/slugify_test.dart: A1: makes a slug
    Expected: 'hello-world'
      Actual: 'hello-world-'
```

**Fix:** fix the code, or the test if the expectation is wrong.

## G7 contract

```text
GATE contract FAILED (1 of 1 criteria)
- A1: no test named 'A1: …' (slugify("Hello, World!") returns "hello-world".)
```

**Fix:** add a test whose name starts with the criterion id and a colon.

## G8 sweep

Reruns the widget tests for `ui_targets` on every surface in `ui.sweep.surfaces`, with real fonts.

```text
GATE sweep FAILED (1 test run(s))
- [sweep 360x640@2.0] counter page matches golden after one tap: A RenderFlex overflowed by 302 pixels on the right.
```

**Fix:** make the layout wrap or scroll at that size; for accessibility failures, enlarge the tap
target, add a label or raise contrast.

## G9 probes

Runs the contract's commands and HTTP requests.

**Fix:** compare the expected and actual result in
the output; for servers, read the log tail. See [add probes](/ritual/how-to/add-probes/).

## G10 reuse and G11 style

Warn about declarations that resemble existing ones, literal colors and font sizes, and widgets
your design system wraps. Read them in the output or the bundle and decide.

## G12 live

Builds and launches a macOS app and fails on runtime errors, keeping a screenshot.

**Fix:** start
with the first error line listed.

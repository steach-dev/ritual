---
title: "Gates"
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

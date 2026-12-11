# Progress

## Current State
- Last updated: 2026-12-11
- Phase: implementation started (M0)
- Active feature: none. feat-002 done; next is feat-003 (toolchain + detector).

## Done
- Harness: AGENTS.md, CLAUDE.md, init.sh, feature_list.json, progress.md
- Blueprint: docs/PRD.md, docs/ARCHITECTURE.md, docs/PLAN.md
- feat-001 package skeleton: `ritual` CLI with 9 stub commands (exit 70 = not implemented)
- feat-002 fixtures: 5 real projects in fixtures/ with locked deps; run by test/fixtures_test.dart (tag `slow`, ~12 s, part of init.sh)
- Docs: Shelf + Dart Frog server support added to MVP (feat-023), Serverpod + Jaspr in P1 (feat-024/025); ARCHITECTURE §3.11

## In Progress
- (none)

## Next
1. Human review of the blueprint; answer PLAN §5 "Unresolved questions".
2. Fold in research-agent findings (items marked [R]).
3. feat-003: toolchain resolver + detector.

## Blockers / Risks
- Research findings not received yet; [R] assumptions are unconfirmed (incl. A2b: Serverpod share).
- Test-rendered screenshots use the Ahem block font; readable UI evidence needs real fonts (added to spike S1).

## Decisions Made
- Ritual is written in Dart. Context: needs package:analyzer. Alternative: TS/Python (rejected: poor Dart parsing).
- Drive existing agent CLIs, starting with Claude Code. Alternative: own agent loop (rejected: generic, not our edge).
- Reuse `dart mcp-server` for runtime/tooling. Verified present in Dart 3.14.2 locally. Alternative: own DTD client (rejected).
- Orchestration is a code state machine; LLMs only plan/implement/repair/review.
- Deterministic tools ship first (M1–M2) so they are useful standalone before autonomy exists.
- Fixtures live in top-level `fixtures/`, not `test/fixtures/`: `dart test` would otherwise discover the fixtures' own tests. Docs updated.
- Backends: Shelf + Dart Frog in MVP (single process, HTTP probes reuse the probe gate); Serverpod P1 (Docker DB, `serverpod generate`, migrations, 3-package tasks); Jaspr P1 (needs browser for hydration).
- Flutter fixtures use `package:material_ui/material_ui.dart`: `package:flutter/material.dart` is deprecated since Flutter 3.47. Found by the analyzer when the fixtures were first written from memory: a live example of PRD problem P-3.
- Only `args` added as a runtime dep; analyzer/yaml/dart_mcp etc. are added by the features that need them.

## Files Modified
feat-002: fixtures/**, test/helpers/fixtures.dart, test/fixtures_test.dart, dart_test.yaml, docs (fixture path + backend support), feature_list.json (feat-023..025).
feat-001: pubspec.yaml, analysis_options.yaml, bin/ritual.dart, lib/src/cli.dart, test/cli_test.dart, .gitignore

## Evidence of Completion
- feat-002: `dart test -t slow` → `+6: All tests passed!` (~12 s); each fixture `dart analyze` → No issues found.
- feat-001: `./init.sh` → analyze 'No issues found!', `+2: All tests passed!`; `ritual --help` lists all 9 commands.

## Notes for Next Session
- Next is feat-003; spikes (feat-004) come before building gates on S1–S4 assumptions.

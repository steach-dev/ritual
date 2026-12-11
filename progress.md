# Progress

## Current State
- Last updated: 2026-12-11
- Phase: implementation started (M0)
- Active feature: none. feat-001 done; next is feat-002 (fixtures).

## Done
- Harness: AGENTS.md, CLAUDE.md, init.sh, feature_list.json, progress.md
- Blueprint: docs/PRD.md, docs/ARCHITECTURE.md, docs/PLAN.md

- feat-001 package skeleton: `ritual` CLI with 9 stub commands (exit 70 = not implemented)

## In Progress
- (none)

## Next
1. Human review of the blueprint; answer PLAN §5 "Unresolved questions".
2. Fold in research-agent findings (items marked [R]).
3. feat-002: test fixtures.

## Blockers / Risks
- Research findings not received yet; [R] assumptions are unconfirmed.

## Decisions Made
- Ritual is written in Dart. Context: needs package:analyzer. Alternative: TS/Python (rejected: poor Dart parsing).
- Drive existing agent CLIs, starting with Claude Code. Alternative: own agent loop (rejected: generic, not our edge).
- Reuse `dart mcp-server` for runtime/tooling. Verified present in Dart 3.14.2 locally. Alternative: own DTD client (rejected).
- Orchestration is a code state machine; LLMs only plan/implement/repair/review.
- Deterministic tools ship first (M1–M2) so they are useful standalone before autonomy exists.

- Only `args` added as a runtime dep; analyzer/yaml/dart_mcp etc. are added by the features that need them.

## Files Modified
feat-001: pubspec.yaml, analysis_options.yaml, bin/ritual.dart, lib/src/cli.dart, test/cli_test.dart, .gitignore

## Evidence of Completion
- feat-001: `./init.sh` → analyze 'No issues found!', `+2: All tests passed!`; `ritual --help` lists all 9 commands.

## Notes for Next Session
- Start with feat-001; spikes (feat-004) come before building gates on S1–S4 assumptions.

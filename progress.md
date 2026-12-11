# Progress

## Current State
- Last updated: 2026-12-11
- Phase: planning done, implementation not started
- Active feature: none. Next is feat-001.

## Done
- Harness: AGENTS.md, CLAUDE.md, init.sh, feature_list.json, progress.md
- Blueprint: docs/PRD.md, docs/ARCHITECTURE.md, docs/PLAN.md

## In Progress
- (none)

## Next
1. Human review of the blueprint; answer PLAN §5 "Unresolved questions".
2. Fold in research-agent findings (items marked [R]).
3. `git init`, then feat-001.

## Blockers / Risks
- Research findings not received yet; [R] assumptions are unconfirmed.
- Repo is not a git repository yet (Ritual itself requires git for worktrees).

## Decisions Made
- Ritual is written in Dart. Context: needs package:analyzer. Alternative: TS/Python (rejected: poor Dart parsing).
- Drive existing agent CLIs, starting with Claude Code. Alternative: own agent loop (rejected: generic, not our edge).
- Reuse `dart mcp-server` for runtime/tooling. Verified present in Dart 3.14.2 locally. Alternative: own DTD client (rejected).
- Orchestration is a code state machine; LLMs only plan/implement/repair/review.
- Deterministic tools ship first (M1–M2) so they are useful standalone before autonomy exists.

## Files Modified
All files above created this session.

## Evidence of Completion
- `./init.sh`: see the session log (planning-phase branch: validates JSON + required docs).

## Notes for Next Session
- Start with feat-001; spikes (feat-004) come before building gates on S1–S4 assumptions.

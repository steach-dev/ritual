# S3 — `claude -p` as the stage runner

**Verdict: PASS (mechanism), full 20/20 criterion deferred to feat-014.** 3/3 capped runs returned
schema-valid plans; the read-only allowlist held. 3 runs instead of 20 to limit spend ($0.24 total).

## Flags verified (Claude Code 2.1.319)
| Need | Flag |
|---|---|
| headless | `-p` |
| structured output, validated | `--json-schema <schema>` → result field `structured_output` |
| usage + cost per stage | `--output-format json` → `usage`, `modelUsage`, `total_cost_usd`, `num_turns` |
| per-stage tool limits | `--allowedTools`, `--disallowedTools` (denials reported in `permission_denials`) |
| hard spend cap per stage | `--max-budget-usd` |
| isolation from the user's own setup | `--setting-sources project`, `--strict-mcp-config` (user hooks/MCP servers would otherwise run inside stages) |
| no session clutter | `--no-session-persistence` |
| MCP servers for the stage | `--mcp-config` |
| stage role prompt | `--append-system-prompt` / `--system-prompt` |

## Evidence (planner on a copy of `fixtures/flutter_riverpod_app`, contract with A1/A2)
| Run | subtype | structured_output | criteria with tests | files_to_change | cost | turns |
|---|---|---|---|---|---|---|
| 1 | success | valid | A1, A2 | profile_screen.dart, profile_screen_test.dart | $0.136 | 7 |
| 2 | success | valid | A1, A2 | same | $0.056 | 7 |
| 3 | success | valid | A1, A2 | same | $0.049 | 7 |

`diff -r` against the fixture: no files changed. `permission_denials`: empty. Models used:
`claude-sonnet-5-5` (default) plus `claude-haiku-5-5` for internal small calls. Cache reads 80–100k
tokens per run (runs 2–3 benefited from prompt caching).

## Decisions
- Runner uses `--output-format json` (not `stream-json`) for plan/review stages: one result object
  with `structured_output` and cost. `stream-json` only if progress display is needed.
- Every stage passes `--max-budget-usd` derived from the contract budget.
- Every stage passes `--setting-sources project --strict-mcp-config`.

## Closed in feat-014
- **20/20 schema-valid plans** (`dart run eval/runner_plans.dart 20 0.30`, Claude Code 2.1.319,
  2026-12-11): 4 runs each on riverpod, bloc, shelf, dart_cli and dart_pkg copies; every run
  `completed`, plan valid, no files changed, no permission denials; 2–6 turns, $0.032–0.048 a
  run, $0.816 total.
- **Budget cap mid-stage**: `subtype: error_max_budget_usd`, `is_error: true`,
  `terminal_reason: budget_exhausted`, `errors: ["Reached maximum budget ($X)"]`, exit code 0;
  top-level `usage` is all zeros, the tokens spent are only in `modelUsage`. The runner maps it to
  `budget_exceeded` and sums `modelUsage`.
- Implement-stage permissions are `Edit`, `Write`, `Bash(dart:*)`, `Bash(flutter:*)`; the
  worktree boundary itself is the orchestrator's (cwd = worktree, G0 scope), feat-015.

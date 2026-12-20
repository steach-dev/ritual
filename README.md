# Ritual

**Your Flutter & Dart standards, enforced on every agent edit.**

Plug Ritual into Claude Code, Antigravity, Codex, or Cursor to inject your project conventions
before line 1 (layers, design system, custom rules, symbol index, and Dart/Flutter skills) and
automatically block overflows, layer leaks, controller leaks, design-system bypasses, and weakened
tests — with zero `contract.yaml` required.

```text
$ ritual verify --task counter
G0  guard    pass
G4  analyze  pass
G6  tests    pass
G8  sweep    fail

GATE sweep FAILED (1 test run(s))
- [sweep 360x640@2.0] counter page matches golden after one tap: A RenderFlex overflowed by 302 pixels on the right.

BLOCKED: fix the failing gates.
```

The code analyzed clean and every unit/widget test passed. Ritual's `sweep` gate re-ran the
screen's widget test at `360×640` with 200% text scaling and real fonts, caught a 302 px overflow,
and handed the exact failure back to the agent.

![An agent says “done”. Ritual’s checks find the screen 302 pixels too wide and send it back. You review only after every check passes.](doc/images/how-ritual-works.png)

## Quick start (2 minutes)

**Requirements:** macOS, Linux, or Windows, git, Dart 3.8+, and your project's
Dart or Flutter SDK.

### 1. Install the CLI

```bash
dart pub global activate ritual_cli
```

The pub package is `ritual_cli`; the command it installs is `ritual`.

### 2. Connect your coding agent (one-time global setup)

- **Claude Code** (verified end-to-end):
  ```text
  /plugin marketplace add steach-dev/ritual
  /plugin install ritual@ritual
  ```
- **Antigravity** (verified end-to-end):
  ```bash
  ritual setup antigravity
  ```
- **Codex / Cursor** (community-tested):
  ```bash
  ritual setup codex   # or: ritual setup cursor
  ```

Or just paste this prompt into your coding agent:

> Set up Ritual in this project using https://ritual.steach.dev/llms.txt

### 3. Enable Ritual in your Dart or Flutter project

```bash
cd your_project
ritual init               # detects stack, layers, theme files, design system; writes ritual.yaml (--yes for agents/CI)
ritual verify             # read-only full check (--affected for fast local loops, --fix to apply format/fix)
```

Once `ritual.yaml` exists, your connected agent automatically receives project conventions and
matching Dart/Flutter skills, searches existing widgets before creating new ones (`ritual_similar`),
and runs verification automatically when it finishes editing Dart files (skipping read-only Q&A
turns and cancellations).

Want team-shared agent config committed to the repo instead of global setup? Run
`ritual init --agent antigravity` (or `claude`, `codex`, `cursor`).

## What Ritual gives your agent

- **MCP project intelligence (`ritual mcp`):** `ritual_find`, `ritual_similar`, `ritual_context`,
  `ritual_conventions`, `ritual_skills`, `ritual_dependents`, `ritual_contract_check`, and
  `ritual_verify`.
- **21 curated Dart & Flutter skills:** Idiomatic Dart 3, Riverpod 2 & 3, Bloc 9, GoRouter,
  AutoRoute, Drift, GetIt/Injectable, Provider/MVVM, Flutter widgets, Flutter/Dart testing,
  codegen, Mix, Forui, Shad, Shelf, Dart Frog, Jaspr, Serverpod — plus your own `.ritual/skills/*.md`
  overrides.
- **14 deterministic verification gates (`ritual verify`):**
  - Blocks hand edits to generated files (`*.g.dart`, `*.freezed.dart`, FlutterFlow, Serverpod) and
    deleted or skipped existing tests (`test_weakened`), and runs `build_runner --delete-conflicting-outputs` / `dart_frog` / `serverpod`.
  - Checks formatting and `dart fix` (read-only by default; `--fix` to rewrite; configurable `enforce.preset: strict`).
  - Runs baselined `dart analyze` (pre-existing debt stays quiet; new errors, warnings, and new-line
    deprecations fail).
  - Enforces architecture layer boundaries (`presentation` / `domain` / `data` / `core`) and
    declarative custom `rules:` (`forbid_import`, `forbid_call` via AST).
  - Runs affected + full tests with pre-existing failure baselining, flake detection, and untested
    new public API checks.
  - Automatically sweeps changed Flutter widget tests across screen sizes and 200% text scaling
    with real fonts (no contract required), catches undisposed controllers / controllers in
    `build()` / `ref.watch` inside callbacks / design-system bypasses / hardcoded `l10n` strings /
    oversized `build()` methods, supports CLI/HTTP/HTML probes and macOS live checks, and runs
    project-defined `gates.custom` commands (`G13`).

## Optional: hands-off autonomous runs

For larger tasks where you want an isolated git worktree (`ritual/<task>`, never merged or pushed)
and a `bundle.md` evidence report:

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
ritual run avatar
```

## Works with

Flutter apps (including flavors) and packages, Melos and Dart pub workspaces, Dart packages and
CLIs, Shelf, Dart Frog, Jaspr (server mode), and Serverpod (experimental).

## Status

Version 1.4.0. Tested on macOS, Linux, and Windows. <!-- x-release-please-version -->

Ritual runs your project's Dart/Flutter tools, tests, and any shell commands written in a task
contract. Read a contract before running it.

## Documentation

Full docs at **[ritual.steach.dev](https://ritual.steach.dev)** (and Markdown for agents at
[llms.txt](https://ritual.steach.dev/llms.txt)):

- [Quickstart](https://ritual.steach.dev/get-started/quickstart/) ·
  [Connect your agent](https://ritual.steach.dev/get-started/connect-your-agent/) ·
  [How Ritual works](https://ritual.steach.dev/get-started/how-ritual-works/)
- [Flutter + agent tutorial](https://ritual.steach.dev/tutorial/verify-a-change/) ·
  [Autonomous run tutorial](https://ritual.steach.dev/tutorial/hand-off-a-task/)
- Reference: [commands](https://ritual.steach.dev/reference/commands/) ·
  [MCP tools](https://ritual.steach.dev/reference/mcp-tools/) ·
  [gates](https://ritual.steach.dev/reference/gates/) ·
  [ritual.yaml](https://ritual.steach.dev/reference/ritual-yaml/) ·
  [contracts](https://ritual.steach.dev/reference/contract/) ·
  [safety](https://ritual.steach.dev/reference/what-ritual-runs/)

[Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) · [MIT license](LICENSE)

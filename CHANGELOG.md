# Changelog

## [1.2.0](https://github.com/steach-dev/ritual/compare/v1.1.1...v1.2.0) (2026-12-18)


### Features

* **agents:** run, set up and hook Codex, Antigravity and Cursor ([#43](https://github.com/steach-dev/ritual/issues/43)) ([cfaa783](https://github.com/steach-dev/ritual/commit/cfaa78307ab90d50e279d285c9a9bc2e4d0c1616)), refs [#41](https://github.com/steach-dev/ritual/issues/41)

## [1.1.1](https://github.com/steach-dev/ritual/compare/v1.1.0...v1.1.1) (2026-12-17)


### Bug Fixes

* **gates:** fail when the test or analyzer command does not run ([2a864ae](https://github.com/steach-dev/ritual/commit/2a864aee77b70512423c84524f7001fcb94a7ddc))
* **gates:** fail when the test or analyzer command does not run ([474ef50](https://github.com/steach-dev/ritual/commit/474ef500587dda3cdb089dbf17ed786ad6c66be5)), refs [#29](https://github.com/steach-dev/ritual/issues/29)

## [1.1.0](https://github.com/steach-dev/ritual/compare/v1.0.0...v1.1.0) (2026-12-17)


### Features

* **init:** tell agents to verify before reporting done ([536f38c](https://github.com/steach-dev/ritual/commit/536f38ca2128671921dd7ca157fe608db3308832))
* **init:** tell agents to verify before reporting done ([7290609](https://github.com/steach-dev/ritual/commit/72906093296cf954a0d6946890fe4d334ea79b41)), refs [#24](https://github.com/steach-dev/ritual/issues/24)

## 1.0.0

First public release, on pub.dev as `ritual_cli`; the command is `ritual`.

- `ritual init`: detects the project and writes `ritual.yaml`.
- `ritual verify`: deterministic gates for code generation, format, fix, analysis, layers, tests,
  contract coverage, sweep, probes, reuse, style and the running app.
- `ritual task` and `ritual run`: a task contract, agents that carry it out, a review stage and a
  verification bundle.
- `ritual mcp` and the intake skill for Claude Code.
- A Claude Code plugin with the intake and verify skills, the MCP server and a hook that runs the
  checks before Claude calls a change done.
- `ritual doctor`: the project, the SDK constraints and the tools it needs.
- Analyzer findings and test failures that predate the change do not block.
- Dart, Flutter, Dart Frog and Jaspr (server mode) projects.
- Serverpod support is experimental.

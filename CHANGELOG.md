# Changelog

## [1.6.0](https://github.com/steach-dev/ritual/compare/v1.5.0...v1.6.0) (2026-12-20)


### Features

* v1.6–v1.7 ecosystem skills v2, G13 custom gates, AOT binaries, ritual audit, GitHub Action, and Windows CI fixes ([#57](https://github.com/steach-dev/ritual/issues/57)) ([62a6f01](https://github.com/steach-dev/ritual/commit/62a6f0148866e2a135a4ee0b391b23419c58f3a5)), refs [#56](https://github.com/steach-dev/ritual/issues/56)

## [1.5.0](https://github.com/steach-dev/ritual/compare/v1.4.0...v1.5.0) (2026-12-20)


### Features

* v1.5 force better Dart & Flutter code by default ([#52](https://github.com/steach-dev/ritual/issues/52)) ([7b5e8a9](https://github.com/steach-dev/ritual/commit/7b5e8a940be8f06591e3b15b9a20792406ab5d47)), refs [#51](https://github.com/steach-dev/ritual/issues/51)

## [1.4.0](https://github.com/steach-dev/ritual/compare/v1.3.0...v1.4.0) (2026-12-20)


### Features

* v1.4 fast affected verification, sweep hardening, Windows support, and skill auto-refresh ([#49](https://github.com/steach-dev/ritual/issues/49)) ([47454e9](https://github.com/steach-dev/ritual/commit/47454e96f461b791257fbab365df04a1ab4e237e)), refs [#48](https://github.com/steach-dev/ritual/issues/48)

## [1.3.0](https://github.com/steach-dev/ritual/compare/v1.2.0...v1.3.0) (2026-12-19)


### Features

* **agents:** interactive-first agent setup, read-only verify, Flutter fixes, and docs overhaul ([#46](https://github.com/steach-dev/ritual/issues/46)) ([65cd7ed](https://github.com/steach-dev/ritual/commit/65cd7ed325a5b51486109ea502f0f17bb9471bf8)), refs [#45](https://github.com/steach-dev/ritual/issues/45)

## [1.2.0](https://github.com/steach-dev/ritual/compare/v1.1.1...v1.2.0) (2026-12-18)

### Features

* **agents:** run, set up and hook Codex, Antigravity and Cursor ([#43](https://github.com/steach-dev/ritual/issues/43)) ([cfaa783](https://github.com/steach-dev/ritual/commit/cfaa78307ab90d50e279d285c9a9bc2e4d0c1616)), refs [#41](https://github.com/steach-dev/ritual/issues/41)

## [1.1.1](https://github.com/steach-dev/ritual/compare/v1.1.0...v1.1.1) (2026-12-17)

### Bug Fixes

* **gates:** fail when the test or analyzer command does not run ([474ef50](https://github.com/steach-dev/ritual/commit/474ef500587dda3cdb089dbf17ed786ad6c66be5)), refs [#29](https://github.com/steach-dev/ritual/issues/29)

## [1.1.0](https://github.com/steach-dev/ritual/compare/v1.0.0...v1.1.0) (2026-12-17)

### Features

* **init:** tell agents to verify before reporting done ([7290609](https://github.com/steach-dev/ritual/commit/72906093296cf954aa0d6946890fe4d334ea79b41)), refs [#24](https://github.com/steach-dev/ritual/issues/24)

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

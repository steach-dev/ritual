# Changelog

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

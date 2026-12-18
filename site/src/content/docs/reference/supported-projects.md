---
title: Supported projects
description: Project types, platforms and what each gate needs.
sidebar:
  order: 8
---

## Project types

| Type | Status |
|---|---|
| Flutter apps and packages | supported |
| Dart packages and CLIs | supported |
| Shelf servers | supported |
| Dart Frog servers | supported; needs `dart_frog` |
| Jaspr | server mode only |
| Serverpod | experimental |

Projects below Dart 2.12 (no null safety) are not supported.

## Host platforms

| Platform | Status |
|---|---|
| macOS | used day to day |
| Linux | Ritual's own tests run in CI |
| Windows | untried; command probes run through `sh` |

The live gate runs on macOS only, for apps with a `macos/` folder.

## Agents

`ritual run` drives Claude Code, Codex or Antigravity. The [MCP tools](/reference/mcp-tools/)
work with any MCP client; see [connect your agent](/how-to/connect-your-agent/).

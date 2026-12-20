---
title: Supported projects & platforms
description: Dart/Flutter stacks, monorepo support, agent tiers, and operating systems Ritual supports.
sidebar:
  label: Supported projects
  order: 7
---

## Platforms & SDKs

| Platform / SDK | Status | Notes |
|---|---|---|
| **Dart SDK** | `>=3.8.0 <4.0.0` | Required to activate `ritual_cli`. Projects may pin their own FVM version. |
| **macOS** | Supported (primary) | Used day-to-day; all 13 gates including G12 (`live`) supported. |
| **Linux** | Supported | Full test suite runs in CI; G12 (`live`) skips cleanly on Linux. |
| **Windows** | Supported | Tested in CI (`windows-latest`); G12 (`live`) skips cleanly on Windows. |

## Project types

| Project type | Status | Special handling |
|---|---|---|
| Flutter apps (including flavors `lib/main_*.dart`) | Supported | G8 responsive/a11y sweep, G11 style, design system catalog, G12 live (macOS). |
| Flutter packages | Supported | Full analyzer, layers, tests, reuse, style, and Flutter skills. |
| Dart packages & CLIs | Supported | Full analyzer, layers, tests, G9 CLI probes, `dart-idioms` & `dart-testing` skills. |
| Melos & Dart pub workspaces (`workspace:`) | Supported | Aggregates member packages, frameworks, and tests across workspace members. |
| Shelf servers | Supported | G9 HTTP probes, `shelf` skill. |
| Dart Frog servers | Supported | G1 `dart_frog build`, G9 HTTP probes, `.dart_frog/**` & `build/**` guard, `dart-frog` skill. |
| Jaspr (server mode) | Supported | G9 HTTP/HTML probes (`body_contains`). Static/client modes are not probed. |
| Serverpod | Experimental | G1 `serverpod generate` + migration check, Compose services for G6/G9, sibling `_client`/`_flutter` packages. |
| FlutterFlow exports | Supported | Auto-protects `lib/flutter_flow/**` in G0 (`guard`). |
| Flame games | Supported | G8 UI sweep automatically skips Flame canvas apps. |

## Coding agents

| Agent | Tier | Global setup | Project setup | Autonomous `ritual run` |
|---|---|---|---|---|
| **Claude Code** | Verified E2E | `/plugin install ritual@ritual` | `ritual init --agent claude` | Yes |
| **Antigravity** | Verified E2E | `ritual setup antigravity` | `ritual init --agent antigravity` | Yes |
| **Codex** | Community-tested | `ritual setup codex` | `ritual init --agent codex` | Yes |
| **Cursor** | Community-tested | `ritual setup cursor` | `ritual init --agent cursor` | No |
| Other MCP / CLI agents | Generic | Manual MCP JSON | `AGENTS.md` + MCP | No |

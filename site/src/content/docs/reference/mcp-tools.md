---
title: "MCP tools"
description: "The tools ritual mcp serves, their arguments and what they return."
sidebar:
  order: 6
---

Served by `ritual mcp` over stdio. The index is refreshed on every call.

| Tool | Arguments | Returns |
|---|---|---|
| `ritual_find` | `query`, `kind?` | Symbols whose name contains `query`, exact matches first. |
| `ritual_similar` | `name`, `kind?` | Symbols named with the same words. |
| `ritual_context` | `goal`, `budget_tokens?` | Project rules, related files, their APIs and symbols to reuse. |
| `ritual_conventions` | none | Rules from `ritual.yaml`. |
| `ritual_dependents` | `path` | Files that import `path`, and its tests. |
| `ritual_contract_check` | `contract` (YAML text) | `valid`, or each problem with its path. |
| `ritual_verify` | `base?`, `task_id?` | The gate table and what to fix, as text. The [`--json` object](/reference/commands/#ritual-verify) as structured content. |

A missing or wrong argument, or a project that cannot be opened, returns a tool error.

`ritual_verify` is the only tool with side effects. It runs the same gates as
[`ritual verify`](/reference/commands/#ritual-verify): it may reformat changed files, and it runs
the project's tests and, with `task_id`, the contract's shell commands. The other tools only
read.

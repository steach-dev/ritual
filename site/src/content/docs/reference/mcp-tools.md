---
title: "MCP tools"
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
| `ritual_verify` | `base?`, `task_id?` | The gate table and what to fix. |

A missing or wrong argument, or a project that cannot be opened, returns a tool error.

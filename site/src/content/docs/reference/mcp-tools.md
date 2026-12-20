---
title: MCP tools
description: Every tool served by ritual mcp, its arguments, and valid enum values.
sidebar:
  label: MCP tools
  order: 2
---

`ritual mcp` serves 8 deterministic tools over stdio. Every call refreshes the incremental AST
index automatically (writing `.ritual/index.json` only when files actually changed).

Every tool also accepts an optional `project` string argument (path to a Dart/Flutter project
directory), defaulting to the MCP server's working directory — allowing globally installed MCP
servers to target any workspace cleanly.

| Tool | Arguments | What it returns |
|---|---|---|
| `ritual_find` | `query`, `kind?`, `limit?`, `project?` | Project symbols containing `query` (exact matches first, then prefixes). Capped at `limit` (default `25`). |
| `ritual_similar` | `name`, `kind?`, `limit?`, `project?` | Existing symbols sharing words with `name` (`AppPrimaryButton` ~ `PrimaryButton`). Call before creating new classes or widgets. |
| `ritual_context` | `goal`, `budget_tokens?`, `project?` | Budgeted Markdown pack: rules, design system, matching skills, top related files (capped at 300 lines/file), dependency signatures, and reuse hints. Works even without `ritual.yaml`. |
| `ritual_conventions` | `project?` | Active rules from `ritual.yaml` (or detected defaults before `ritual init`): generated globs, layers, framework overrides, design system, and matching skill names. |
| `ritual_skills` | `name?`, `project?` | Full Markdown bodies of Dart/Flutter skills matching this project (bundled + `.ritual/skills/*.md`). Pass `name` to read one specific skill. |
| `ritual_dependents` | `path`, `project?` | Every project file that imports `path` (project-relative, e.g. `lib/a.dart`) and every test covering it. |
| `ritual_contract_check` | `contract`, `project?` | Validates `contract.yaml` text against the project: returns `"valid"` or every problem with its YAML path. |
| `ritual_verify` | `base?`, `task_id?`, `package?`, `affected?`, `project?` | Runs read-only verification gates against `base` (default `HEAD`), returning both text and structured JSON (`{blocked, summary, gates}`). Pass `affected: true` for fast incremental checks or `package` for a workspace member. |

## Valid `kind` values

For `ritual_find` and `ritual_similar` (and `ritual find --kind`):

`class`, `widget`, `mixin`, `extension`, `extension_type`, `enum`, `function`, `typedef`,
`variable`, `provider`, `token`.

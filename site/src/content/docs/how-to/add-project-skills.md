---
title: Skills and context packs
description: How Ritual selects Dart/Flutter skills, serves them to interactive agents over MCP, and loads project overrides from .ritual/skills/.
sidebar:
  label: Skills & context packs
  order: 4
---

Linters and gates catch mechanical errors, but architecture and framework idioms require judgment.
Ritual ships **11 concise Dart & Flutter skills** that load automatically based on your project's
dependencies — both for interactive agents (`ritual_skills`, `ritual_conventions`, `SessionStart`)
and for autonomous `ritual run` stages.

## Bundled skills

| Skill | Loads when | Prevents |
|---|---|---|
| `dart-idioms` | Always | Java-style Dart, `!` abuse, missing sealed/pattern usage |
| `dart-testing` | Non-Flutter Dart projects | Brittle mocks, machine-state leaks, sleeps in tests |
| `flutter-widgets` | Flutter projects | `setState` after dispose, controllers leaked, deep rebuild trees |
| `flutter-testing` | Flutter projects | Fragile widget tests, missing `pumpAndSettle`, mock-heavy tests |
| `flutter-ui-judgment` | Flutter projects | Overflowing rows, tiny tap targets, missing semantics, hardcoded styles |
| `riverpod-3` | `flutter_riverpod`, `hooks_riverpod`, or `riverpod` 3.x | Legacy `StateNotifier`, `ref.read` in `build`, missing `ref.mounted` |
| `bloc-9` | `flutter_bloc` or `bloc` 8.x–9.x | Logic in widgets, emitting after close, mutable state |
| `go-router` | `go_router` ≥ 12 | Mixing `Navigator.push`, string-built paths, redirect loops |
| `codegen` | `build_runner` | Hand-edited generated files, broken `part` directives, Freezed errors |
| `dart-frog` | `dart_frog` | Broken middleware/context usage and route conventions |
| `shelf` | `shelf` | Unhandled handler errors, broken middleware pipelines |

If `pubspec.lock` is absent (for example in a library package or fresh clone), Ritual falls back to
the dependencies declared in `pubspec.yaml`. If `ritual.yaml` sets `frameworks.state` (e.g.
choosing `riverpod` in a repo that also depends on `bloc`), conflicting skills are automatically
excluded.

## Adding or overriding project skills

Drop any Markdown file in `.ritual/skills/<name>.md`. A file with the same `name:` as a bundled
skill replaces it; a new name adds your team's own rules:

```markdown
---
name: api-errors
applies_when: { dependency: dio }
stages: [plan, implement, repair, review]
prevents: "Swallowing DioException or returning raw HTTP status codes to widgets"
max_tokens: 400
---
# API error handling

- Map every `DioException` in the repository layer to a `sealed class ApiFailure`.
- Never import `package:dio/dio.dart` inside `presentation/`.
```

### Front matter fields

- `name` (required): unique skill identifier.
- `applies_when` (optional): `{ dependency: <pkg>, dependencies: [<pkg>, ...], version: "<semver>", flutter: true|false, framework: <id> }`. Omit to always load.
- `stages` (required): subset of `[plan, implement, repair, review]`.
- `prevents` (required): concrete failure mode this skill exists to stop.
- `max_tokens` (required): strict token cap checked by `ritual doctor` and `ritual run`.

Run `ritual doctor` to validate every file in `.ritual/skills/`.

## How context packs stay within budget

`ritual context "<goal>"` (and `ritual_context` over MCP) packs sections in priority order and
trims from the end when approaching `budget_tokens` (default `12000`):

1. **Goal** (never dropped)
2. **Project rules** (`ritual.yaml` conventions, design system rules, matching skill list, `AGENTS.md`/`CLAUDE.md`/`GEMINI.md`)
3. **Related files** (top 8 non-generated files matching the goal, capped at 300 lines per file)
4. **APIs those files use** (one-hop dependency signatures)
5. **Existing symbols to reuse** (top 15 lookalike symbols outside the matched files)

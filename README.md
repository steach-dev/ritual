# Ritual

When your coding agent says a Dart or Flutter change is finished, Ritual checks. It runs your
analyzer and tests, tries your screens at other sizes, and gives anything that fails back to the
agent. You review the evidence.

Here it is checking a change to a counter screen. The code analyzes clean and the tests pass:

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

Each line is one check, a gate, numbered in the order it runs (four of the thirteen are shown).
The `sweep` gate reran the screen's widget test on a 360×640 phone with text at 200%
(`360x640@2.0`), and there the new row is 302 pixels too wide. During an autonomous run, that
message goes back to the agent, which has to fix the row before the run can finish.

## How it works

![An agent says “done”. Ritual’s checks find the screen 302 pixels too wide and send it back. You review only after every check passes.](doc/images/how-ritual-works.png)

## What you get

- A branch, `ritual/<task>`, that Ritual never merges or pushes.
- A `bundle.md` for each run: your acceptance criteria with their evidence, gate results, the
  agent's decisions, and what the run cost.
- Limits on repair rounds, minutes and dollars, set in `ritual.yaml`.

## What it catches

- Hand edits to `*.g.dart` and `*.freezed.dart`, and codegen nobody reran.
- Deprecated APIs on new lines, judged against the versions you have locked.
- Imports that cross your layer boundaries.
- Acceptance criteria with no passing test.
- Overflow, small tap targets, missing labels and low contrast, across screen sizes.
- Runtime errors when the app launches on macOS.
- Wrong output from a CLI, or a wrong response from your server.
- New widgets that duplicate yours, and hard-coded colours (these two warn without blocking).

## Install

You need git, Dart 3.14, and your project's own Dart or Flutter SDK. Autonomous runs also need a
coding agent, billed to your account: Claude Code, Codex or Antigravity.

```bash
dart pub global activate ritual_cli
```

The package is `ritual_cli`; the command it installs is `ritual`.

Then connect your agent, so it gets Ritual's tools and the checks run each time it stops. For
Codex, Antigravity or Cursor, run `ritual init --agent codex` (or `antigravity`, `cursor`) in the
project. For Claude Code, add the plugin:

```
/plugin marketplace add steach-dev/ritual
/plugin install ritual@ritual
```

See [connect your agent](https://ritual.steach.dev/how-to/connect-your-agent/) for what each one gets.

## Use it

Check the changes you already have:

```bash
cd your_project
ritual init      # asks a few questions, writes ritual.yaml
ritual verify
```

Hand a task to the agent:

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
ritual run avatar
```

With `--agent`, your agent asks you what the change must do and writes it down as a contract.
`ritual run` works in a separate git worktree, so your checkout stays as it was. Both start the
agent set by `runner.kind` in `ritual.yaml`: Claude Code by default, or Codex or Antigravity.
`ritual help` lists every command.

## Works with

Flutter apps and packages, Dart packages and CLIs, Shelf, Dart Frog, Jaspr (server mode) and
Serverpod (experimental).

## Status

Version 1.1.1. It has been used on macOS only. An evaluation against a plain agent is unfinished, <!-- x-release-please-version -->
so there are no performance numbers to quote.

Ritual runs your tests, the shell commands written in a task contract, and your compose services.
Read a contract before you run it.

## Next

More agent runners, browser checks for web apps, and the evaluation results.

## Docs

The documentation is at [ritual.steach.dev](https://ritual.steach.dev).

Start with the [quickstart](https://ritual.steach.dev/get-started/quickstart/), the
[tutorial](https://ritual.steach.dev/tutorial/verify-a-change/) or [how Ritual works](https://ritual.steach.dev/get-started/how-ritual-works/).
Stuck? See [troubleshooting](https://ritual.steach.dev/help/troubleshooting/).

How to [set up a project](https://ritual.steach.dev/how-to/set-up-a-project/),
[write a contract](https://ritual.steach.dev/how-to/write-a-contract/), [add probes](https://ritual.steach.dev/how-to/add-probes/) and
[review a run](https://ritual.steach.dev/how-to/read-a-bundle/).

Reference: [commands](https://ritual.steach.dev/reference/commands/), [ritual.yaml](https://ritual.steach.dev/reference/ritual-yaml/),
[contracts](https://ritual.steach.dev/reference/contract/), [gates](https://ritual.steach.dev/reference/gates/),
[MCP tools](https://ritual.steach.dev/reference/mcp-tools/).

Background: [about the gates](https://ritual.steach.dev/explanation/about-the-gates/) and
[the human at both ends](https://ritual.steach.dev/explanation/about-human-at-both-ends/).

[Safety](https://ritual.steach.dev/reference/what-ritual-runs/) · [Architecture](doc/ARCHITECTURE.md) · [Requirements](doc/PRD.md) ·
[Release plan](doc/RELEASE.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) ·
[MIT license](LICENSE)

# Ritual

A Dart CLI and MCP server that runs AI coding agents on Dart and Flutter tasks inside
deterministic verification gates.

You agree the scope and acceptance criteria at the start. Claude Code does the work in an isolated
git worktree until the gates pass or a limit stops it. You review the branch and the verification
bundle at the end.

**Experimental.** Not yet published to pub.dev. Whether it beats a plain agent has not been
established: the evaluation is unfinished.

## What it checks

The checks are code, not prompts.

| Gate | Fails or warns on |
|---|---|
| G0 guard | hand edits to generated files, changes outside the task scope, unapproved dependencies |
| G1 codegen | code generation errors; a Serverpod table model changed without a migration |
| G2 format, G3 fix | nothing: they rewrite the changed files and report it |
| G4 analyze | new analyzer errors and warnings, deprecated API on changed lines |
| G5 layers | imports that break your layer rules |
| G6 tests | failing tests |
| G7 contract | an acceptance criterion with no passing test |
| G8 UI sweep | overflow and accessibility failures across screen sizes and text scales |
| G9 probes | a command or HTTP request that does not answer as the contract says |
| G10 reuse | warns: a new symbol that resembles an existing one |
| G11 style | warns: hard-coded colours and text sizes, widgets your design system wraps |
| G12 live | runtime errors when the app is launched |

## Requirements

- Dart SDK 3.14, which Ritual is developed on. Older versions are untested.
- git. Your project must be in a git repository.
- [Claude Code](https://claude.com/claude-code), for `ritual run` and `ritual task new --agent`.
  Runs are billed to your account; `ritual.yaml` caps each one.
- Your project's own Dart or Flutter SDK, on `PATH` or pinned with `.fvmrc`.
- Only if your project uses them: `dart_frog_cli`, the `serverpod` CLI, Docker.

Only macOS has been used. Linux is untested. Windows is untried and probes run through `sh`.

**Ritual executes code.** It runs your project's tests, the shell commands written in a task
contract, and your compose services. Read a contract before you run it.

## Install

From a checkout:

```bash
dart pub global activate --source path .
ritual --help
```

## First use

In your project:

```bash
ritual doctor                       # what Ritual detects
ritual init                         # writes ritual.yaml after a few questions
ritual verify                       # run the gates on your uncommitted changes
```

To hand a task to the agent:

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
ritual run avatar
```

`--agent` asks you questions and writes the contract. Without it you get a draft to complete, and
`ritual task check avatar` validates it. `ritual run` leaves the work on the branch
`ritual/avatar` and writes `.ritual/runs/avatar/<run>/bundle.md`. It never merges or pushes.

## Commands

| Command | Does |
|---|---|
| `doctor` | print the detected project profile and toolchain |
| `init` | detect the project and write `ritual.yaml` |
| `index`, `find` | build and search the symbol index |
| `context` | print the context pack for a goal |
| `task new`, `check`, `revise` | create and validate a task contract |
| `verify` | run the gates on the current changes |
| `run` | run a task until its gates pass; `--resume` continues a stopped run |
| `mcp` | serve Ritual's tools over MCP |

`ritual help <command>` lists the options.

`ritual mcp` offers `ritual_find`, `ritual_similar`, `ritual_context`, `ritual_conventions`,
`ritual_dependents`, `ritual_contract_check` and `ritual_verify` to your own agent.

## Supported projects

Dart packages and CLIs, Flutter apps and packages, and these servers:

| Server | Limits |
|---|---|
| Shelf, Dart Frog | |
| Jaspr | server mode only |
| Serverpod | partial: tests in the client and Flutter packages are not run; not yet tried on a real Serverpod project |

The live gate (G12) needs a `macos/` folder and a macOS host.

## More

- [Product requirements](docs/PRD.md) and [architecture](docs/ARCHITECTURE.md)
- [Release checklist](docs/RELEASE.md) and [how documentation is written](docs/WRITING.md)
- Contributing: [AGENTS.md](AGENTS.md). Run `./init.sh` before committing.

## License

[MIT](LICENSE)

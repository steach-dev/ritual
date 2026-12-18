---
title: How to use Ritual with any agent
description: Give Gemini CLI, Codex, Cursor, VS Code or any other agent Ritual's checks and tools.
sidebar:
  label: Use with any agent
  order: 5
---

You need the [`ritual` command installed](/get-started/install/) and `ritual.yaml` in the project.
For Claude Code, the [plugin](/how-to/use-with-claude-code/) does all of this for you.

## Tell the agent to run the checks

Any agent that can run shell commands can use Ritual with no setup beyond its instruction file.
Add this to `AGENTS.md` (`GEMINI.md` for Gemini CLI, `CLAUDE.md` for Claude Code):

```markdown
## Checks

This project uses Ritual. Before you call a Dart or Flutter change done, run `ritual verify`
and fix what it reports until it exits 0. If you committed during the task, pass
`--base <the commit you started from>`. `ritual verify` may reformat the files you changed.
Do not run `ritual run` or `ritual task new --agent`: they start paid sessions.
```

## Give it the tools over MCP

`ritual mcp` serves [project search, context and the checks](/reference/mcp-tools/) over stdio.
Add it to your client's config:

| Client | File | Format |
|---|---|---|
| Claude Code, VS Code | `.mcp.json` | `{"mcpServers": {"ritual": {"command": "ritual", "args": ["mcp"]}}}` |
| Cursor | `.cursor/mcp.json` | Same as `.mcp.json`. |
| Gemini CLI | `.gemini/settings.json` | Same `mcpServers` key as `.mcp.json`. |
| Codex | `~/.codex/config.toml` | See below. |

For Codex:

```toml
[mcp_servers.ritual]
command = "ritual"
args = ["mcp", "--project", "/path/to/your/project"]
```

A config outside the project, like Codex's, needs `--project`, because the client may start the
server in another folder. If the client cannot find `ritual`, use the full path from
`which ritual`.

## Check it

Ask the agent to call `ritual_conventions`. It should answer with the rules from your
`ritual.yaml`.

Ritual has been used with Claude Code only. The other configs follow each client's documentation;
if one no longer works, [report it](https://github.com/steach-dev/ritual/issues).

Autonomous runs (`ritual run`) support Claude Code only.

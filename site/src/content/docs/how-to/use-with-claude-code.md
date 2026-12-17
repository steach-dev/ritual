---
title: How to use Ritual with Claude Code
sidebar:
  label: Use with Claude Code
  order: 5
---

You need the [`ritual` command installed](/ritual/get-started/install/).

## Add the plugin

In Claude Code:

```text
/plugin marketplace add steach-dev/ritual
/plugin install ritual@ritual
```

It adds Ritual's [MCP tools](/ritual/reference/mcp-tools/) and two skills: one writes a task
contract with you, the other runs the checks before Claude calls a change done.

In a project with `ritual.yaml`, the plugin also runs the checks when Claude finishes a turn that
changed Dart files. If they block, Claude gets the report and repairs once; if they still block, you
are told to run `ritual verify`.

## Or set up one project

Run `ritual init` and answer yes to the Claude Code question. It writes
`.claude/skills/ritual-intake` and adds the server to `.mcp.json`.

## Write a contract by talking

Ask Claude for a Ritual task, or start from the command line:

```bash
ritual task new avatar "Add an avatar to the profile screen" --agent
```

Claude reads the project, asks one batch of questions and writes the contract. Ritual checks it.

## Use another agent

Any MCP client can run the server over stdio. In `.mcp.json` form:

```json
{
  "mcpServers": {
    "ritual": { "command": "ritual", "args": ["mcp"] }
  }
}
```

Autonomous runs (`ritual run`) support Claude Code only.

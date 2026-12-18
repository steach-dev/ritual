import { pages, section, url } from '../lib/markdown';
import { sections } from '../lib/sections.mjs';

export async function GET() {
  const all = await pages();
  const groups = sections.flatMap(([folder, label]) => [
    `## ${label}`,
    '',
    ...all
      .filter((page) => section(page) === folder)
      .map(
        ({ id, data }) =>
          `- [${data.title}](${url(id)})${data.description ? `: ${data.description}` : ''}`,
      ),
    '',
  ]);
  return new Response(
    [
      '# Ritual',
      '',
      "> A Dart CLI and MCP server that checks a coding agent's work on Dart and Flutter projects with",
      "> the project's own analyzer and tests, and gives failures back to the agent. You review the",
      "> evidence, not the agent's report.",
      '',
      'Install with `dart pub global activate ritual_cli`, then run `ritual init` and `ritual verify`',
      'in your project. Every page below is Markdown; all of them in one file:',
      'https://ritual.steach.dev/llms-full.txt',
      '',
      '## For AI agents',
      '',
      '- Before you call a Dart or Flutter change done, run `ritual verify` and fix what it reports',
      '  until it exits 0. Exit 1 means a blocking gate failed. Pass `--base <ref>` if you committed',
      '  during the task: the default, `HEAD`, only sees uncommitted work. Add `--json` to read the',
      '  result as data; `blocked` is true when a gate that blocks failed.',
      '- `ritual verify` formats and runs `dart fix` on changed files, runs the tests and, with',
      "  `--task`, the contract's shell commands. Expect your files to be rewritten.",
      '- `ritual run` and `ritual task new --agent` start agent sessions (Claude Code, Codex or',
      '  Antigravity, by `runner.kind` in ritual.yaml) billed to the user.',
      '  Do not start them unless the user asked.',
      `- Setup for your agent: ${url('how-to/connect-your-agent')}`,
      '',
      ...groups,
    ].join('\n'),
  );
}

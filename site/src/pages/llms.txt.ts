import { agentPreamble, pages, section, url } from '../lib/markdown';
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
      '> A Dart/Flutter quality harness for AI coding agents: MCP project intelligence,',
      '> framework skills, and deterministic verification gates (`ritual verify` and stop hooks).',
      '',
      'Every page below is Markdown; all pages (agent-ordered) in one file:',
      'https://ritual.steach.dev/llms-full.txt',
      '',
      agentPreamble,
      '',
      ...groups,
    ].join('\n'),
  );
}

import { pages, url } from '../lib/markdown';

export async function GET() {
  const links = (await pages()).map(
    ({ id, data }) =>
      `- [${data.title}](${url(id)})${data.description ? `: ${data.description}` : ''}`,
  );
  return new Response(
    [
      '# Ritual',
      '',
      '> A Dart CLI and MCP server that runs AI coding agents on Dart and Flutter tasks behind',
      '> deterministic checks. You agree what done means first and review the evidence at the end.',
      '',
      'Install with `dart pub global activate ritual_cli`, then run `ritual init` and `ritual verify`',
      'in your project. `ritual run` needs Claude Code and costs money.',
      '',
      'All pages in one file: https://ritual.steach.dev/llms-full.txt',
      '',
      '## Pages',
      '',
      ...links,
      '',
    ].join('\n'),
  );
}

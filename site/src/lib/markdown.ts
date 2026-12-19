import { getCollection, type CollectionEntry } from 'astro:content';
import { diagrams } from './diagrams';
import { agentSectionOrder, sections } from './sections.mjs';

type Page = CollectionEntry<'docs'>;

const site = 'https://ritual.steach.dev';

/** The folder a page lives in: its section. */
export const section = (page: Page) => page.id.split('/')[0];

export async function pages(order: string[] = sections.map(([folder]) => folder)) {
  const all = await getCollection('docs', ({ id }) => id !== 'index' && id !== '404');
  const rank = (page: Page) => {
    const index = order.indexOf(section(page));
    return index === -1 ? 99 : index;
  };
  return all.sort(
    (a, b) =>
      rank(a) - rank(b) ||
      (a.data.sidebar.order ?? 99) - (b.data.sidebar.order ?? 99) ||
      a.id.localeCompare(b.id),
  );
}

export async function agentPages() {
  return pages(agentSectionOrder);
}

export const agentPreamble = [
  '## For AI agents',
  '',
  '- **Install & set up non-interactively:** `dart pub global activate ritual_cli`, then run',
  '  `ritual init --yes` in the project (add `--agent claude|antigravity|codex|cursor` for',
  '  project-scoped config, or `ritual setup <agent>` once for global setup). Do not run plain',
  '  `ritual init` without `--yes` in non-interactive shells.',
  '- **Before writing Dart/Flutter code:** call `ritual_conventions` and `ritual_skills` (or',
  '  `ritual_context`) via MCP, and call `ritual_similar` before creating new widgets or classes.',
  '- **Before reporting a change done:** call `ritual_verify` (or run `ritual verify`). It is',
  '  read-only by default; exit 0 means ready, exit 1 means a blocking gate failed. Pass',
  '  `--base <ref>` if you committed during the task (`HEAD` only checks uncommitted work),',
  '  `--fix` to apply `dart format` and `dart fix`, and `--json` for structured output.',
  '- **Paid commands:** `ritual run` and `ritual task new --agent` launch separate agent sessions.',
  '  Do not run them unless the user explicitly asked.',
  `- Agent setup guide: ${site}/get-started/connect-your-agent.md`,
].join('\n');

const capitalize = (word: string) => word[0].toUpperCase() + word.slice(1);

function rewriteInternalLinks(text: string): string {
  return text.replace(/\]\(\/([^)#\s]+?)\/?(#[^)\s]*)?\)/g, (_, slug: string, hash = '') => {
    if (slug.endsWith('.md') || slug.endsWith('.txt') || slug.includes('.')) {
      return `](${site}/${slug}${hash})`;
    }
    return `](${site}/${slug}.md${hash})`;
  });
}

// MDX components become clean Markdown for agents.
export function toMarkdown({ data, body = '' }: Page) {
  const text = body
    .replace(/^import .*$\n?/gm, '')
    .replace(/<Diagram name="(\w+)" \/>/g, (_, name: keyof typeof diagrams) =>
      `> *Diagram:* ${diagrams[name].text}`,
    )
    .replace(
      /<LinkCard title="([^"]+)" href="([^"]+)"(?: description="([^"]+)")?[^>]*\/>/g,
      (_, title, href, description) => `- [${title}](${href})${description ? `: ${description}` : ''}`,
    )
    // Tab contents sit four spaces in, where Markdown would read a fence as indented code.
    .replace(/<Tabs[^>]*>([\s\S]*?)<\/Tabs>/g, (_, tabs: string) =>
      tabs
        .replace(/^ {4}/gm, '')
        .replace(/^[ \t]*<TabItem label="([^"]+)">[ \t]*$/gm, '**$1**')
        .replace(/^[ \t]*<\/TabItem>[ \t]*$/gm, ''),
    )
    .replace(/<Aside type="(\w+)">([\s\S]*?)<\/Aside>/g, (_, type: string, content: string) =>
      `**${capitalize(type)}:** ${content.trim()}`
        .split('\n')
        .map((line) => `> ${line.trim()}`)
        .join('\n'),
    )
    .replace(/^:::(\w+)\s*\n([\s\S]*?)\n:::\s*$/gm, (_, type: string, content: string) =>
      `**${capitalize(type)}:** ${content.trim()}`
        .split('\n')
        .map((line) => `> ${line.trim()}`)
        .join('\n'),
    )
    .replace(/^[ \t]*<\/?(Steps|Card|CardGrid)\b[^>]*>[ \t]*$/gm, '')
    // Options after a fence's language only style the site's code blocks.
    .replace(/^([ \t]*```\w+) .*$/gm, '$1')
    .replace(/\n{3,}/g, '\n\n');
  return `# ${data.title}\n\n${rewriteInternalLinks(text).trim()}\n`;
}

export const url = (id: string) => `${site}/${id}.md`;

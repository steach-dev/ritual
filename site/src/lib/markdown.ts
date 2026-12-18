import { getCollection, type CollectionEntry } from 'astro:content';
import { diagrams } from './diagrams';
import { sections } from './sections.mjs';

type Page = CollectionEntry<'docs'>;

const site = 'https://ritual.steach.dev';

/** The folder a page lives in: its section. */
export const section = (page: Page) => page.id.split('/')[0];

export async function pages() {
  const all = await getCollection('docs', ({ id }) => id !== 'index' && id !== '404');
  const rank = (page: Page) => sections.findIndex(([folder]) => folder === section(page));
  return all.sort(
    (a, b) =>
      rank(a) - rank(b) ||
      (a.data.sidebar.order ?? 99) - (b.data.sidebar.order ?? 99) ||
      a.id.localeCompare(b.id),
  );
}

const capitalize = (word: string) => word[0].toUpperCase() + word.slice(1);

// MDX components become the Markdown they stand for.
export function toMarkdown({ data, body = '' }: Page) {
  const text = body
    .replace(/^import .*$\n?/gm, '')
    .replace(/<Diagram name="(\w+)" \/>/g, (_, name: keyof typeof diagrams) => diagrams[name].text)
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
    .replace(/^[ \t]*<\/?(Steps|Card|CardGrid)\b[^>]*>[ \t]*$/gm, '')
    // Options after a fence's language only style the site's code blocks.
    .replace(/^([ \t]*```\w+) .*$/gm, '$1')
    .replace(/\n{3,}/g, '\n\n')
    .replace(/\]\(\//g, `](${site}/`);
  return `# ${data.title}\n\n${text.trim()}\n`;
}

export const url = (id: string) => `${site}/${id}.md`;

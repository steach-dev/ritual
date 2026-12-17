import { getCollection, type CollectionEntry } from 'astro:content';
import { diagrams } from './diagrams';

const site = 'https://ritual.steach.dev';

// The order a reader, or an agent, should meet the sections in.
const sections = ['get-started', 'tutorial', 'explanation', 'how-to', 'reference', 'help'];

export async function pages() {
  const all = await getCollection('docs', ({ id }) => id !== 'index' && id !== '404');
  const rank = (page: CollectionEntry<'docs'>) => sections.indexOf(page.id.split('/')[0]);
  return all.sort(
    (a, b) =>
      rank(a) - rank(b) ||
      (a.data.sidebar.order ?? 99) - (b.data.sidebar.order ?? 99) ||
      a.id.localeCompare(b.id),
  );
}

// MDX components become the Markdown they stand for.
export function toMarkdown({ data, body = '' }: CollectionEntry<'docs'>) {
  const text = body
    .replace(/^import .*$\n?/gm, '')
    .replace(/<Diagram name="(\w+)" \/>/g, (_, name: keyof typeof diagrams) => diagrams[name].text)
    .replace(/<LinkCard title="([^"]+)" href="([^"]+)"[^>]*\/>/g, '- [$1]($2)')
    .replace(/<TabItem label="([^"]+)">/g, '**$1**')
    .replace(/^\s*<\/?(Aside|Steps|Tabs|TabItem|Card|CardGrid)\b[^>]*>\s*$\n?/gm, '')
    .replace(/\]\(\//g, `](${site}/`);
  return `# ${data.title}\n\n${text.trim()}\n`;
}

export const url = (id: string) => `${site}/${id}.md`;

import { pages, toMarkdown } from '../lib/markdown';

export async function GET() {
  return new Response((await pages()).map(toMarkdown).join('\n---\n\n'));
}

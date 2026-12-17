import type { APIRoute } from 'astro';
import { pages, toMarkdown } from '../lib/markdown';

export async function getStaticPaths() {
  return (await pages()).map((page) => ({ params: { slug: page.id }, props: { page } }));
}

export const GET: APIRoute = ({ props }) => new Response(toMarkdown(props.page));

import { defineRouteMiddleware } from '@astrojs/starlight/route-data';

// An agent that lands on a page can find the same page as Markdown.
export const onRequest = defineRouteMiddleware(({ locals }) => {
  const { id, entry, head } = locals.starlightRoute;
  if (entry.data.template === 'splash' || id === '404') return;
  head.push({ tag: 'link', attrs: { rel: 'alternate', type: 'text/markdown', href: `/${id}.md` } });
});

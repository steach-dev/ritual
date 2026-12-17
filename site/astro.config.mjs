import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import linksValidator from 'starlight-links-validator';

const repository = 'https://github.com/steach-dev/ritual';

// One sidebar group per Diátaxis type, filled from its folder (doc/WRITING.md).
const group = (label, directory) => ({ label, items: [{ autogenerate: { directory } }] });

export default defineConfig({
  site: 'https://steach-dev.github.io',
  base: '/ritual',
  integrations: [
    starlight({
      title: 'Ritual',
      social: [{ icon: 'github', label: 'GitHub', href: repository }],
      editLink: { baseUrl: `${repository}/edit/main/site/` },
      lastUpdated: true,
      sidebar: [
        group('How-to guides', 'how-to'),
        group('Reference', 'reference'),
        group('Explanation', 'explanation'),
      ],
      plugins: [linksValidator()],
    }),
  ],
});

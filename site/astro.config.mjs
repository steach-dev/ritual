import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import linksValidator from 'starlight-links-validator';
import { sections } from './src/lib/sections.mjs';

const repository = 'https://github.com/steach-dev/ritual';

// Syntax highlighting by brightness only, to match the monochrome theme.
const codeTheme = (name, type, [background, text, dim, strong]) => ({
  name,
  type,
  colors: { 'editor.background': background, 'editor.foreground': text },
  settings: [
    { settings: { background, foreground: text } },
    { scope: ['comment', 'punctuation'], settings: { foreground: dim } },
    {
      scope: ['keyword', 'storage', 'entity.name', 'support.function'],
      settings: { foreground: strong },
    },
  ],
});

// One sidebar group per Diátaxis type, filled from its folder (doc/WRITING.md).
const group = (label, directory) => ({ label, items: [{ autogenerate: { directory } }] });

export default defineConfig({
  site: 'https://ritual.steach.dev',
  redirects: {
    '/explanation/how-ritual-works/': '/get-started/how-ritual-works/',
    '/explanation/about-the-gates/': '/get-started/how-ritual-works/',
    '/explanation/about-human-at-both-ends/': '/get-started/how-ritual-works/',
    '/explanation/the-run-loop/': '/get-started/how-ritual-works/',
    '/explanation/contracts/': '/how-to/write-a-contract/',
    '/explanation/context-and-skills/': '/how-to/add-project-skills/',
    '/get-started/install/': '/get-started/quickstart/',
    '/how-to/set-up-a-project/': '/get-started/quickstart/',
    '/how-to/use-with-claude-code/': '/get-started/connect-your-agent/',
    '/how-to/use-with-other-agents/': '/get-started/connect-your-agent/',
    '/how-to/connect-your-agent/': '/get-started/connect-your-agent/',
    '/how-to/add-probes/': '/how-to/write-a-contract/',
    '/how-to/read-a-bundle/': '/reference/bundle/',
    '/reference/skills/': '/how-to/add-project-skills/',
    '/help/glossary/': '/help/faq/',
  },
  integrations: [
    starlight({
      title: 'Ritual',
      logo: { src: './src/assets/logo.svg' },
      favicon: '/favicon.svg',
      head: [
        {
          tag: 'meta',
          attrs: { property: 'og:image', content: 'https://ritual.steach.dev/og-image.png' },
        },
        { tag: 'meta', attrs: { property: 'og:image:width', content: '1200' } },
        { tag: 'meta', attrs: { property: 'og:image:height', content: '630' } },
        {
          tag: 'meta',
          attrs: {
            property: 'og:image:alt',
            content: 'Ritual — Deterministic Gates for Coding Agents',
          },
        },
        {
          tag: 'meta',
          attrs: { name: 'twitter:image', content: 'https://ritual.steach.dev/og-image.png' },
        },
      ],
      components: { PageTitle: './src/components/PageTitle.astro' },
      routeMiddleware: './src/routeData.ts',
      customCss: [
        '@fontsource-variable/geist',
        '@fontsource-variable/geist-mono',
        './src/styles/monochrome.css',
      ],
      expressiveCode: {
        themes: [
          codeTheme('mono-dark', 'dark', ['#111111', '#b4b4b4', '#6e6e6e', '#ffffff']),
          codeTheme('mono-light', 'light', ['#fafafa', '#404040', '#8f8f8f', '#000000']),
        ],
        defaultProps: { frame: 'none' },
        styleOverrides: {
          borderRadius: '10px',
          borderColor: 'var(--sl-color-hairline)',
          frames: { frameBoxShadowCssValue: 'none' },
        },
      },
      social: [{ icon: 'github', label: 'GitHub', href: repository }],
      editLink: { baseUrl: `${repository}/edit/main/site/` },
      lastUpdated: true,
      sidebar: [
        ...sections.map(([directory, label]) => group(label, directory)),
        { label: 'Changelog', link: `${repository}/releases` },
      ],
      plugins: [linksValidator()],
    }),
  ],
});

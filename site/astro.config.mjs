import { defineConfig } from 'astro/config';
import starlight from '@astrojs/starlight';
import linksValidator from 'starlight-links-validator';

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
  redirects: { '/explanation/how-ritual-works/': '/get-started/how-ritual-works/' },
  integrations: [
    starlight({
      title: 'Ritual',
      logo: { src: './src/assets/logo.svg' },
      favicon: '/favicon.svg',
      components: { PageTitle: './src/components/PageTitle.astro' },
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
        group('Get started', 'get-started'),
        group('Tutorial', 'tutorial'),
        group('Concepts', 'explanation'),
        group('How-to guides', 'how-to'),
        group('Reference', 'reference'),
        group('Help', 'help'),
        { label: 'Changelog', link: `${repository}/releases` },
      ],
      plugins: [linksValidator()],
    }),
  ],
});

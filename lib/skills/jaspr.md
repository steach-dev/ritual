---
name: jaspr
applies_when: {dependency: jaspr, framework: jaspr}
stages: [plan, implement, repair, review]
prevents: "Importing dart:html or web APIs into server-rendered code, forgetting @client on interactive components, and breaking SSR hydration"
max_tokens: 800
---
# Jaspr

- **Respect the server/client boundary.** Never import `package:web/web.dart` or browser-only APIs
  in server entrypoints (`lib/main.server.dart`) or shared SSR components unless gated behind
  `kIsWeb` or conditional imports.
- **Mark interactive islands with `@client`.** Keep static markup server-rendered; annotate only
  components needing browser interactivity with `@client` and rerun `build_runner` to regenerate
  `*.client.dart` / `jaspr_options.dart`.
- **Deterministic SSR output.** Avoid side effects or non-deterministic values (`DateTime.now()`,
  `Random`) inside `build()` so server HTML matches client hydration cleanly.
- **Semantic HTML & accessibility.** Use semantic elements (`header`, `main`, `nav`, `button`,
  `a`) with `href` for navigation and `button` for actions — never clickable `div`s without
  keyboard semantics.
- **Test components and SSR routes.** Use `jaspr_test` (`testComponents`) for component rendering
  and HTTP probes (`body_contains`) for server-rendered pages.

---
name: auto-route
applies_when: {dependency: auto_route, framework: auto_route}
stages: [plan, implement, repair, review]
prevents: "Mixing Navigator.push with AutoRoute, hand-editing *.gr.dart, forgetting @RoutePage() annotations, and unguarded deep-link parameters"
max_tokens: 800
---
# auto_route

- **Annotate every destination with `@RoutePage()`.** Register the generated `*Route.page` in
  `AppRouter.routes` and rerun `build_runner` to update `*.gr.dart`. Never edit `*.gr.dart`.
- **One navigation API.** Use `context.router.push(...)`, `context.router.replace(...)`,
  `context.router.navigate(...)`, or `context.router.maybePop()`. Do not mix in raw
  `Navigator.push(MaterialPageRoute(...))`.
- **Typed route arguments & path params.** Pass primitive IDs via `@PathParam('id')` or
  `@QueryParam('tab')` so deep links and web URLs reconstruct the screen without transient objects.
- **Tabs & nested stacks.** Use `AutoTabsRouter` / `AutoTabsScaffold` and declare nested routes
  under `children:` on the parent `AutoRoute`.
- **Guards stay pure and terminating.** Every `AutoRouteGuard.onNavigation` path must call either
  `resolver.next()` or `resolver.redirect(...)` (never leave the resolver hanging).
- **Widget tests.** Pump `MaterialApp.router(routerConfig: router.config())` when testing
  navigation flows.

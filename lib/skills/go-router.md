---
name: go-router
applies_when: {dependency: go_router, version: ">=12.0.0", framework: go_router}
stages: [plan, implement, repair, review]
prevents: "Navigator.push alongside GoRouter, locations built by string concatenation, redirects that loop or never return null, and go where push was meant"
max_tokens: 800
---
# go_router

- **One navigation system.** Navigate with `context.go`, `context.push`, `context.pop`; don't
  mix in `Navigator.push` with `MaterialPageRoute`, which bypasses the router's state.
- **go vs push.** `go` replaces the stack to match the location (tabs, top-level destinations);
  `push` adds a page you come back from (details, forms).
- **Add routes where the others are.** Find the existing `GoRouter` configuration and add a
  `GoRoute(path: ..., name: ..., builder: ...)` there; nested paths go under their parent's
  `routes:`. Tabs with their own stacks use the project's `StatefulShellRoute` if it has one.
- **Named or typed locations.** Prefer `context.goNamed('profile', pathParameters: {'id': id})`
  or the project's typed routes over `'/profile/' + id`. Read parameters with
  `state.pathParameters['id']` and `state.uri.queryParameters`.
- **Redirects.** `redirect` returns null when no redirect is needed and must not redirect to a
  location that redirects again. Auth redirects check the current location first.
- **Pass ids, not objects.** Use `extra` only for transient UI data; a deep link must be
  able to rebuild the page from the path.
- **Tests** pump `MaterialApp.router` with a router built from the same routes.

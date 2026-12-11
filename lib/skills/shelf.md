---
name: shelf
applies_when: {dependency: shelf}
stages: [plan, implement, repair, review]
prevents: "Handlers that throw instead of answering an error status, bodies read twice, routes missing from the Router, and handlers built inside main so tests can't call them"
max_tokens: 800
---
# Shelf

- **Handlers answer, they don't throw.** Return `Response.notFound`, `Response.badRequest`,
  `Response(422, body: ...)` for expected failures. An uncaught exception becomes a 500 and
  Ritual's probe gate fails on "Error thrown by handler" in the server log.
- **Keep the handler testable.** Build the `Handler` in a library function (for example
  `buildHandler()` in `lib/`) that `bin/server.dart` serves and tests call directly with
  `Request('GET', Uri.parse('http://localhost/todos/1'))`.
- **Routing.** Add routes to the existing `Router` (`shelf_router`): `router.get('/todos/<id>',
  handler)`; constrain parameters (`<id|[0-9]+>`) instead of parsing and failing later.
  Match the HTTP method the contract names; `router.delete`, `router.post`, and so on.
- **Bodies.** `await request.readAsString()` once; decode JSON in a `try` and answer 400 on
  `FormatException`. Responses with JSON set `content-type: application/json`.
- **Middleware** goes in the existing `Pipeline` (`addMiddleware`), keeping `logRequests()`.
- **Port from the environment.** The server reads `PORT` (Ritual starts it on a free port) and
  binds the address the project already uses.
- **No blocking work** (`sleep`, sync file I/O on large files) inside handlers.

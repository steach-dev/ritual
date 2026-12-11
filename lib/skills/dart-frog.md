---
name: dart-frog
applies_when: {dependency: dart_frog}
stages: [plan, implement, repair, review]
prevents: "Edits to the generated .dart_frog and build folders, route files whose parameters don't match onRequest, handlers that ignore the HTTP method, and dependencies created per request instead of provided by middleware"
max_tokens: 800
---
# Dart Frog

- **Routes are files.** `routes/todos/index.dart` serves `/todos`; `routes/todos/[id].dart`
  serves `/todos/<id>` and its `onRequest(RequestContext context, String id)` takes the
  parameter in path order. Never edit `.dart_frog/` or `build/`: `dart_frog build` generates
  them, and Ritual reruns it when route files are added or removed.
- **Check the method.** One file serves every method: switch on `context.request.method` and
  answer `Response(statusCode: HttpStatus.methodNotAllowed)` for the rest.
- **Answer, don't throw.** Return `Response(statusCode: HttpStatus.notFound)` and friends for
  expected failures; `Response.json(body: ...)` for JSON. An uncaught exception is a 500 and
  fails Ritual's probe gate.
- **Dependencies via middleware.** `routes/_middleware.dart` exports
  `Handler middleware(Handler handler) => handler.use(provider<TodoRepository>((_) => repo));`
  and routes read it with `context.read<TodoRepository>()`. Don't construct repositories inside
  `onRequest`.
- **Bodies.** `await context.request.json()` or `.body()`; validate and answer 400 on bad input.
- **Tests** call `onRequest` directly with a mocked `RequestContext` (mocktail): stub
  `context.request` and `context.read<T>()`, then assert the status and `await response.json()`.

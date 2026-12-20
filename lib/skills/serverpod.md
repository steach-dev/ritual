---
name: serverpod
applies_when: {dependency: serverpod, framework: serverpod}
stages: [plan, implement, repair, review]
prevents: "Hand-editing lib/src/generated/, changing table .spy.yaml models without serverpod create-migration, ignoring Session auth, and printing instead of session.log"
max_tokens: 900
---
# Serverpod

- **Models live in `*.spy.yaml`.** Define serializable models and database tables in `.spy.yaml`,
  then run `serverpod generate`. Never edit `lib/src/generated/**` or the generated `*_client`
  package by hand.
- **Table changes require a migration.** Any change to a `.spy.yaml` with `table:` must be paired
  with `serverpod create-migration` so `migrations/` stays in sync.
- **Validate auth & inputs on every Endpoint.** Check `await session.authenticated` (or
  `requireLogin => true`) before accessing user data; validate parameters explicitly instead of
  trusting client input.
- **Use `session.log`, never `print`.** Log structured messages and exceptions through
  `session.log(..., level: LogLevel.error, exception: e, stackTrace: st)`.
- **Keep database calls transactional.** Use `session.db.transaction((transaction) async { ... })`
  for multi-row updates and pass `transaction: transaction` into every nested query.
- **Test endpoints with `withServerpod`.** Write integration tests against the test session
  harness and assert both happy paths and unauthorized/invalid-input failures.

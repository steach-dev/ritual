---
name: drift-2
applies_when: {dependency: drift}
stages: [plan, implement, repair, review]
prevents: "Changing Drift tables without bumping schemaVersion and adding a migration, blocking the UI with unindexed queries, and touching real files in unit tests"
max_tokens: 900
---
# Drift

- **Every schema change needs a migration.** When adding/removing/altering a `Table` or column,
  increment `schemaVersion` on `@DriftDatabase` and add the matching `onUpgrade` step
  (`m.createTable`, `m.addColumn`, `m.alterTable`). Never edit `*.g.dart` by hand — rerun
  `build_runner`.
- **Keep queries typed.** Prefer Drift's Dart query builder (`select`, `watch`, `into`, `update`)
  or `.drift` files over raw string-interpolated SQL; bind all parameters via `Variable`.
- **Streams for reactive UI.** Expose `.watch()` / `.watchSingleOrNull()` from repositories for
  UI screens instead of polling `.get()` after every write.
- **Batch and transact writes.** Wrap multi-statement writes in `transaction(() async { ... })`
  and bulk inserts in `batch((b) { ... })`.
- **Hermetic in-memory tests.** Construct databases in tests with `NativeDatabase.memory()` (or
  `DatabaseConnection(NativeDatabase.memory())`) and close them in `addTearDown(db.close)`.
- **Test migrations.** For schema bumps, verify upgrading from `schemaVersion - 1` using Drift's
  `SchemaVerifier` when generated schemas exist.

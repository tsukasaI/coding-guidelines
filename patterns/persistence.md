---
paths:
  - "**/*.sql"
  - "**/migrations/**"
  - "**/*-store.ts"
  - "**/d1.rs"
---

# Persistence

Specializes `principles.md` for database access. Load with the language file
for the task; when this file was auto-loaded on its own (from a SQL or
adapter file), read the language guide too for the language-specific adapter
rules. Schema-first: the SQL schema and queries are the source of
truth; typed access code is generated from them (`patterns/codegen.md`).

## Repository design

- One repository port per aggregate root, defined by its consumer, with only
  the methods that consumer calls. NEVER a repository per table.
- Repositories accept and return domain types. Row/record structs are
  adapter-internal; converting a row into a domain value is a parse — it goes
  through the domain constructor and can fail (a corrupt row is a boundary
  error, not a panic).
  - A list/display read MAY skip a row whose stored JSON fails to parse, so
    one corrupt row does not break the whole view. Such a read MUST be a
    dedicated read-model port whose name or contract says it may omit rows.
    The skipped row MUST be logged with its key and the parse error, NEVER
    the stored value. An error message can quote that value (V8's
    `JSON.parse` does), so log the error's kind, not its raw message, unless
    the parser is known not to quote its input. A read whose aggregate is
    presented or used as a correct total, or whose result feeds a decision
    or a write, MUST fail instead of skipping. NEVER substitute a default
    for an unparseable stored value, on any path: the default would pass for
    real data. A write path MUST NOT be built on the result of a
    row-skipping read.
- Read models MAY bypass the domain: a report/list view gets its own small
  read port returning purpose-built DTOs. Do not reconstruct aggregates just
  to flatten them again.
- Express query intent in the port (`OrdersWithLines(ctx, month)`), NEVER
  lazy navigation from entities. N+1 is solved in the adapter with joins or
  batching, invisible to the consumer.

Ref: Repository (https://martinfowler.com/eaaCatalog/repository.html); DDD
Aggregate (https://martinfowler.com/bliki/DDD_Aggregate.html); CQRS
(https://martinfowler.com/bliki/CQRS.html). The consumer-defined port and
repository-per-aggregate-not-table rules and the corrupt-JSON-row rule are
house rules.

## Transactions

- Atomicity is a port capability (principles.md "Dependency direction", which
  bans driver transaction types in port signatures). Two forms: one
  transactional method on a single port, or a `UnitOfWork` port owned by the
  application layer.
- One use case = at most one transaction. Keep it short: NEVER make network
  calls, dispatch domain events, or run logging loops inside the transaction.

```go
// Good: the port exposes atomicity as intent; the adapter owns the driver tx
type Checkout interface {
    // PlaceOrder persists the order and decrements stock atomically.
    PlaceOrder(ctx context.Context, o order.Order) error
}

// Adapter (the only place that sees pgx.Tx):
func (s *PgStore) PlaceOrder(ctx context.Context, o order.Order) error {
    return pgx.BeginFunc(ctx, s.pool, func(tx pgx.Tx) error {
        if err := insertOrder(ctx, tx, o); err != nil { return err }
        return decrementStock(ctx, tx, o.Lines)
    })
}
```

- When several repositories must commit together, that is one aggregate
  boundary drawn wrong or a `UnitOfWork` port, NEVER a driver transaction
  threaded through two ports.

Ref: Unit of Work (https://martinfowler.com/eaaCatalog/unitOfWork.html). The
port-level atomicity and one-transaction-per-use-case rules are house rules.

## Migrations

- Migrations are versioned SQL files, committed to VCS, forward-only. NEVER
  edit a migration that has been applied; write a new one. Treat a migration
  as applied once it is merged to the default branch or run against any
  shared database; one that exists only on an unmerged branch may be edited.
- One schema change per migration, named for its intent.
- Zero-downtime changes follow expand–contract: add the new column/table,
  dual-write, backfill, switch reads, then drop the old one — each step its
  own migration and deploy.

Ref: Evolutionary Database Design (https://martinfowler.com/articles/evodb.html);
Parallel Change, expand and contract
(https://martinfowler.com/bliki/ParallelChange.html). The forward-only and
never-edit-an-applied-migration rules are house rules.

## Tools

Default choice: a project that records a different choice (with its reason) in
its CLAUDE.md or README follows that instead.

| Language | Query layer | Migrations |
|---|---|---|
| Go | sqlc (typed Go generated from SQL) on pgx | golang-migrate or goose |
| Rust | sqlx `query!`/`query_as!` (compile-time checked; commit the `.sqlx` offline data from `cargo sqlx prepare`) | `sqlx::migrate!` with `migrations/` |
| TypeScript | pgtyped (types generated from SQL queries); kysely as the typed query builder where queries must be composed dynamically | any versioned-SQL runner; keep files in `migrations/` |
| Cloudflare D1 (TS, Rust) | hand-written SQL via `db.prepare(sql).bind(...)` (TS) / `D1Database::prepare(..).bind(&[..])` (`worker` crate) | numbered SQL files, `wrangler d1 migrations apply` (`migrations_dir`) |

Only the table is the choice. The bullets below it are rules, not choices
(hand-written SQL checked against the real schema, a generated typed access
layer, no hand-built SQL strings, the D1 bind rules): a different tool
replaces a product, never a rule. The D1 rules apply only to projects that
use D1.

- All three follow the same rule: SQL is written by hand and checked against
  the real schema; the typed access layer is generated, NEVER hand-rolled
  string concatenation. Generated-code handling rules: `patterns/codegen.md`.
- Exception, Cloudflare D1: no query generator targets it (sqlx has no D1
  driver and does not build for Workers' Wasm; pgtyped is Postgres-only). Hand-written `prepare(..).bind(..)` is allowed there
  under these rules: every value is bound; SQL text comes only from
  constants, NEVER interpolated input; row types are declared in the adapter
  next to the query (TS projects MAY generate row types from the schema,
  e.g. kysely-codegen, and use only the types).
- D1 has no interactive transactions: a multi-statement atomic write is one
  `db.batch([...])` call, which is the transaction (see Transactions).

- pgtyped's release activity: see `patterns/tool-status.md`
  before adopting it in a new project.

Ref: sqlc (https://docs.sqlc.dev/en/latest/); sqlx offline mode
(https://docs.rs/sqlx/latest/sqlx/macro.query.html) and `migrate!`
(https://docs.rs/sqlx/latest/sqlx/macro.migrate.html); PgTyped
(https://pgtyped.dev/); D1 Worker API
(https://developers.cloudflare.com/d1/worker-api/d1-database/) and D1
migrations (https://developers.cloudflare.com/d1/reference/migrations/);
OWASP SQL Injection Prevention Cheat Sheet
(https://cheatsheetseries.owasp.org/cheatsheets/SQL_Injection_Prevention_Cheat_Sheet.html).

## Anti-patterns AI agents produce around persistence

1. **ORM-entity-as-domain-object**: annotated persistence classes doubling as
   domain types, dragging the driver into the domain. Keep row types in the
   adapter and parse into domain types.
2. **Driver transaction through the port**: `tx pgx.Tx` / `tx: Transaction`
   parameters on port methods (see Transactions above and principles.md).
3. **Repository-per-table with CRUD×N**: mechanical `GetX/SaveX/DeleteX` for
   every table. Ports exist per aggregate and per consumer need.
4. **Hand-built SQL strings** with interpolated input: NEVER do this
   (injection); parameterize, or better, use the generated query layer
   (on D1, bound parameters over constant SQL).
5. **Editing an applied migration** to "fix" it. Applied migrations are
   history; write the next one.

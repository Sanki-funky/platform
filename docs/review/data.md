# Data

Tables, transactions, migrations, event sourcing and projections. Tenant columns and row-level security are
in [multitenancy.md](multitenancy.md), message contracts and consumers in [events.md](events.md).

## Tables

**DATA-1 · blocker · No foreign key or JOIN across services.** Another service's entity is only an ID here.
[05 s10] *Good example:* `product_id` in `sale_lines`.

**DATA-2 · blocker · Copy what must not change later.** A sale stores the price and recipe version it was made
with. Looking them up again later rewrites history. [05 s21, s31]
*Look for:* a report or deduction that reads the current price or the latest recipe for an old sale.

## Transactions

**DATA-3 · blocker · A change and its event are saved together.** Saving to the database and then publishing to
NATS loses the event if the pod dies in between; the other order announces something that never happened.
Insert the event into `outbox` in the same transaction. [05 s50, s51]
*Look for:* `Publish` in a use case or handler, or after `tx.Commit`.
*Good example:* `Create` in `sales-service/internal/adapters/postgres/sales.go`.

**DATA-4 · should-fix · One transaction changes one aggregate.** An aggregate is the smallest group that must be
consistent together, such as a sale and its lines. Between aggregates use events. [02-C s16]

**DATA-5 · should-fix · No remote call inside a transaction.** It holds a connection and locks for as long as the
other side takes. The outbox relay is the exception: it publishes while holding its rows, in small batches.

**DATA-6 · blocker · Let the database settle races.** Uniqueness comes from a unique index and "only once" from
`ON CONFLICT DO NOTHING` plus the affected row count. `SELECT` and then `INSERT` lets two concurrent
requests both pass. [ours]

**DATA-7 · blocker · No lost updates.** Change by a difference (`quantity = quantity + $1`), or check a version
(`WHERE id = $1 AND version = $2`) and handle zero rows. Reading a value, computing in Go and writing it back
needs `SELECT … FOR UPDATE`. [05 s61]

**DATA-8 · should-fix · Lock rows in a fixed order,** or two transactions can deadlock.
*Good example:* `ApplySale` in inventory sorts ingredient IDs first.

## Queries

**DATA-9 · should-fix · No N+1.** A query or remote call inside a loop over results becomes one batch query
(`= ANY($1)`) or one batch API call. [05 s38]

**DATA-10 · should-fix · Every new query has an index that fits it,** starting with `tenant_id`. Lists have a
`LIMIT` and an `ORDER BY` that is unique at the end, for example `created_at DESC, id DESC`.

**DATA-11 · blocker · Parameters, never string concatenation,** in SQL. Sort columns come from a fixed list.

## Migrations

**DATA-12 · blocker · The version still running must survive the migration.** During a rollout old and new pods
use the same schema. A rename or removal takes three deployments: [10 s20]

1. *Expand:* add the new column, nullable or with a default.
2. *Migrate:* write both, copy old rows, switch reading to the new one.
3. *Contract:* drop the old column once no old version runs.

*Look for:* `DROP COLUMN`, `RENAME`, a changed type, or `NOT NULL` without a default, in the same PR as the
code that needs it.

**DATA-13 · blocker · An applied migration is never edited.** Fix it with a new file.

**DATA-14 · should-fix · Migrations stay quick.** Watch for table rewrites and long locks. On a table that already
has data, build indexes with `CREATE INDEX CONCURRENTLY`, which goose needs marked `-- +goose NO TRANSACTION`.

**DATA-15 · should-fix · What accumulates also gets removed:** published outbox rows, processed event IDs,
idempotency keys, logs. The PR that adds such a table says how old rows leave it. Keep processed IDs longer
than the stream keeps messages (30 days for `SALES`), or a replay counts twice. [05 s54, 09 s44]

## Workflows across services (saga)

Applies to ordering: draft → approved → PDF → sent → received.

**DATA-16 · blocker · Every step can be repeated or undone.** Order the steps: first those that can be
compensated, then the one that decides (the pivot), then only those that can be retried until they succeed.
Sending an email can't be undone, so it belongs at or after the pivot. [05 s58, s59]

**DATA-17 · blocker · Undoing is a new business step,** such as a cancellation event or a stock movement in the
other direction. The original record stays. [05 s59]

**DATA-18 · should-fix · Show the state in between.** Others can see a half-finished workflow, so give it an
explicit status (`waiting_to_send`) and check it before each step. [05 s60, s61]

## Event sourcing: inventory

`stock_movements` is the history and `stock_levels` the current state derived from it.

**DATA-19 · blocker · The history is append-only.** No `UPDATE` or `DELETE` on `stock_movements`. A mistake is
corrected by another movement. [05 s66]

**DATA-20 · blocker · Level and movement change in the same transaction.** Any path that changes
`stock_levels` without a matching movement breaks the rebuild.

**DATA-21 · should-fix · Old events stay readable.** A new field gets a default when reading; a changed meaning is
a new event type. [05 s69] Where a decision depends on the current state of a stream, use
`UNIQUE (stream, version)` to catch concurrent writers. [05 s66]

**DATA-22 · note · Only where history has value.** Stock yes; suppliers, menus and settings are plain tables. [05 s70]

## Projections (CQRS): reporting

**DATA-23 · blocker · A projection is idempotent,** and stores its checkpoint or processed event ID in the same
transaction as the view. [05 s75] *Look for:* `total = total + $1` without a duplicate check.

**DATA-24 · blocker · A late event doesn't overwrite newer data.** Compare a version or `occurredAt`:
`WHERE product_id = $1 AND version < $2`. [05 s55]

**DATA-25 · should-fix · The view can be rebuilt from zero.** Say where the events come from, since `SALES` keeps
only 30 days. Build the new view next to the old one, then switch. [05 s76] Rebuilding from the source is
also a demo the course asks for.

**DATA-26 · note · The UI is honest about delay:** "processing", or a "last updated" time. [05 s77]

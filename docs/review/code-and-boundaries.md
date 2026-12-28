# Code and service boundaries

Load for every PR. [development.md](../development.md) describes the folders and
[services.md](../services.md) says who owns what.

## Service boundaries

**CODE-1 · blocker · One owner per piece of data.** Only the owning service writes it, and others get it
through its API or events. No service connects to another's database, not even to read. [05 s10]
*Look for:* another service's connection string, a table that copies another service's data and is also
edited here.

**CODE-2 · should-fix · A rule lives in the service that owns the concept.** Recipes and units belong to
catalog, stock to inventory, prices at the time of sale to sales. A PR that makes two services change
together for one business change is a sign the rule is in the wrong place. [02-C s36, s38]

**CODE-3 · should-fix · Command, query or event?** [02-C s23, s24]

| Situation | Use |
| --- | --- |
| The caller needs the result to continue | REST or gRPC, with a timeout and a plan for failure |
| Something happened and others may care | Event in the past tense: `sales.completed` |
| One receiver must do something, later is fine | Asynchronous command, `202 Accepted` and a status to check |
| Another service's data is read again and again | A local copy kept up to date from events |

*Look for:* an event that is really an instruction (`send.email`), a synchronous call whose result isn't used.

**CODE-4 · should-fix · Short call chains.** At most 3 synchronous calls deep, about 10 calls for one user
action, and no cycles between services. [02-C s38] A new synchronous call from sales deserves extra
scrutiny: whatever it depends on can stop the till.

**CODE-5 · should-fix · No shared domain library.** Services share contracts (`.proto`, OpenAPI, event
schemas), not Go types with business rules. Some duplicated code between services is fine. [02-C s38]
Inventory importing catalog's generated gRPC package is a contract, so it's fine.

**CODE-6 · should-fix · Translate at the edge.** Another service's or provider's model is mapped to our own
types in the adapter. Its field names and enums don't reach `domain` or `usecase`. [02-C s45]

## Onion layers

**CODE-7 · should-fix · Dependencies point inward.** `domain` imports no SQL, HTTP, gRPC or NATS package.
`usecase` imports `domain` and defines the interfaces it needs. `adapters` and `web` implement or call
them. Only `cmd/api` connects everything. [ours]
*Look for:* `pgx`, `net/http` or `nats.go` imported in `domain` or `usecase`; SQL in a handler.

**CODE-8 · should-fix · Business rules sit in `domain`.** Handlers translate and use cases coordinate. A rule
written in a handler is skipped by the next caller: a consumer, a gRPC method, a test. [ours]

**CODE-9 · should-fix · Typed errors, mapped once.** The domain returns typed or sentinel errors, wrapped with
`%w`. Only `web` turns them into status codes, and only consumers turn them into ack, retry or drop. [ours]

**CODE-10 · note · Interfaces where they earn their place:** to swap an implementation or test in isolation.
One interface per struct is noise. [ours]

## Go

**CODE-11 · blocker · Every goroutine has an owner.** Someone cancels it and waits for it before the pool or
connection it uses closes. *Good example:* the relay in `sales-service/cmd/api/main.go`.

**CODE-12 · should-fix · Pass the caller's `ctx` on.** It carries the tenant, the deadline and the
cancellation. `context.Background()` inside a request loses all three. `context.WithoutCancel` is right for
finishing work during shutdown, together with its own timeout.

**CODE-13 · should-fix · Release what you open:** `rows.Close()`, `resp.Body.Close()`, `tx.Rollback` after
`Begin`, `cancel()`. A forgotten one drains the pool slowly and shows up as unrelated timeouts.

**CODE-14 · should-fix · Handle each error once:** return it with context, or log it and act on it. An ignored
error needs a comment that says why it's safe.

**CODE-15 · blocker · Money in whole cents, quantities in whole base units** (`g`, `ml`, `pcs`), as integers.
No `float64` for either. [ours]

## Tests

**CODE-16 · should-fix · New behaviour comes with a test that fails without it.** Domain rules get unit tests,
adapters run against a real PostgreSQL and not a mock. [05 s88]

**CODE-17 · should-fix · Test the unhappy path of anything distributed:** duplicate event, dependency down, late
or stale message, a second tenant, compensation. That's where the lost sale is. [05 s88]

## Documentation

**CODE-18 · should-fix · The contract changes with the code.** `openapi.yaml`, `.proto`, event schema, README
settings table and `.env.example` are updated in the same PR.

**CODE-19 · note · Decisions that are hard to reverse get an ADR** in `docs/adr/`: one page with context,
decision and consequences, including the bad ones. Replace an old ADR with a new one instead of deleting
it. [02-C s40] *Worth one:* a new service, datastore, protocol or tenant isolation model.

**CODE-20 · note · Small PRs.** Most outages come from changes, and small ones are easier to review and to
undo. [10 s2, s59] When a PR mixes independent changes, suggest how to split it.

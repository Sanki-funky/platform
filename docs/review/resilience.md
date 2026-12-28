# Resilience

What happens when something is slow, down or repeated. For every remote call in a PR, ask: what does the
person at the till see when it hangs? A slow dependency is worse than a dead one, because it holds on to our
connections while we wait. [09 s9]

## Timeouts

**RES-1 · blocker · Every remote call has a time limit:** HTTP, gRPC, NATS, database, external APIs. Go's
`http.Client` waits forever by default. [09 s13] *Good example:* `context.WithTimeout` in
`sales-service/internal/adapters/catalog/client.go`, one limit for the whole lookup.

**RES-2 · should-fix · The limit is a setting and has a reason:** slightly above what 99.9% of healthy calls need and
below the caller's patience. [09 s14]

**RES-3 · should-fix · Limits shrink along the chain.** The gateway waits longer than sales, sales longer than catalog.
Otherwise the inner service keeps working on an answer nobody is waiting for. gRPC passes the deadline on with
`ctx`. Plain HTTP passes on only the cancellation, so there the limits have to be set to match. [09 s15, s16]

## Retries

**RES-4 · blocker · Retry only what is temporary and safe to repeat.** [09 s18]

| Retry | Don't |
| --- | --- |
| Connection refused or reset, `503`, `429` after `Retry-After` | `400`, `401`, `403`, `404`, `409`, `422` |
| Timeout of an idempotent call | Timeout of a call that isn't idempotent: it may have worked |

**RES-5 · should-fix · Growing delay with randomness, and a last attempt:** `rand(0, min(max, base × 2^n))`. Without
randomness every client comes back at the same moment. [09 s21]

**RES-6 · should-fix · Retry at one level only.** Three attempts on three levels are 27 calls to a service that's already
in trouble. When a consumer redelivers, the client inside it doesn't retry as well. [09 s23]

## When a dependency is down

**RES-7 · should-fix · Circuit breaker around calls that can fail for longer:** the email provider, the PDF function,
catalog from sales. Slow calls count as failures. A business refusal such as "not found" doesn't. [09 s27, s29]

**RES-8 · should-fix · A decided fallback.** It doesn't use the same dependency, it's quick, the user can see it, and it's
measured. [09 s31] What we've promised:

| Down | What still works |
| --- | --- |
| inventory | Selling; stock catches up later |
| NATS | Selling; events wait in the outbox |
| Email provider or PDF function | The order stays "waiting to send" and goes out later |
| reporting | Everything except dashboards |

**RES-9 · blocker · A fallback never invents facts.** No zero price or empty recipe when catalog doesn't answer. Report
the failure, or use a stored value marked with its age.

**RES-10 · should-fix · Check before the expensive work:** input, permission and an open breaker first, then
reservations and writes. [09 s43]

## Load

**RES-11 · should-fix · Everything that can grow has a limit:** pools, queues, goroutines, in-memory caches (with an
expiry), batches. An unlimited queue only delays the failure. [09 s37, s44] *Look for:* `go func()` per item or
request, an unlimited channel or map, `io.ReadAll` on a body without a limit.

**RES-12 · note · Pools are sized by calculation:** concurrent work = requests per second × seconds each takes. [02 s28]
The pools of all pods together stay under PostgreSQL's `max_connections`.

**RES-13 · should-fix · A slow dependency gets its own limit** on concurrent calls, so it can't take every connection from
the rest. [09 s37]

## Health and shutdown

**RES-14 · blocker · Liveness checks only the process.** With a dependency in it, a 20-second database failover restarts
every pod at once. [09 s64, s65]

**RES-15 · should-fix · Readiness checks only what the service can't work without:** usually its own database. Not
other services. The answer doesn't include raw error text ([API-4](api.md)).

**RES-16 · blocker · Orderly shutdown.** On `SIGTERM`: readiness fails, no new requests, current ones finish, then
consumers and relays stop, then connections close. `preStop` + shutdown timeout stay below the grace period.
[09 s66] A new background worker joins this order in `main.go`.

**RES-17 · should-fix · Start without dependencies.** The process starts when NATS or the database isn't there yet, and
connects in the background. Invalid configuration is different: that stops it ([CFG-2](config-and-observability.md)).

## Proof

**RES-18 · should-fix · Test the failure, not only the code path:** a fake that times out, answers `503`, or answers
after the change was made. The course wants a demo with a service down, so note in the PR how to show it. [09 s70, s75]

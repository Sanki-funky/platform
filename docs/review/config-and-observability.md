# Configuration and observability

## Configuration

**CFG-1 · should-fix · What differs between environments comes from environment variables.** The same image runs
everywhere. [06b s5, s50] *Look for:* `if env == "prod"`, a hardcoded address, limit or timeout.

**CFG-2 · should-fix · Checked at startup.** An invalid value stops the service, so the rollout stops and the old
version keeps serving. [06b s13] All of it goes through `internal/config`; no `os.Getenv` elsewhere.
*Good example:* `sales-service/internal/config/config.go`, which reports all errors at once and never prints
secret values.

**CFG-3 · should-fix · Every setting is documented** in the README table and `.env.example`: purpose, default, unit. The
chart's `values.yaml` has it too. The course grades this.

**CFG-4 · should-fix · Changing a setting restarts the pods.** Our charts put values directly in the Deployment, which does
that. A chart that mounts a ConfigMap or Secret needs a `checksum/config` annotation. [03 s54, 06b s17]

**CFG-5 · should-fix · Settings changed at runtime have a safe way to fail.** They're read in the background and never on
each request; the last good value stays in use when the source is down or sends nonsense. [06b s26]

**CFG-6 · should-fix · Data that controls behaviour is checked like code:** plans, limits, rules and flags have a
schema, bounds and a review. [10 s12, s35]

**CFG-7 · note · Feature flags** have an owner, a removal date and a safe default. Both branches are tested, and an old
name is never used again. [10 s44, s63]

## Logs

**OBS-1 · should-fix · Structured JSON on stdout through `slog`,** a fixed message and the details as fields:
`logger.Error("order not sent", "order_id", id)`. No `fmt.Println`. [11 s7]

**OBS-2 · blocker · No secrets or personal data:** passwords, tokens, `Authorization` headers, connection URLs, emails,
names, whole request bodies. IDs are fine. [11 s7]

**OBS-3 · should-fix · Enough to follow one sale through all services:** `service`, `tenant_id`, `event_id` or the entity's
ID, and `trace_id` once tracing is in. Consumers log the event ID and which delivery it is.

**OBS-4 · note · The level says who should act.** `Error`: a person must look. `Warn`: it recovers by itself, such as a
retry. A client's mistake (4xx) isn't our error. Health checks stay on `Debug`.

## Metrics

**OBS-5 · should-fix · Labels have few possible values:** service, route pattern, method, status. Tenant, user, product, raw
path or error text multiply the series; those belong in logs and traces. [11 s10]
*Good example:* `routeLabel` in `internal/web/httpapi/observability.go`.

**OBS-6 · should-fix · New work can be measured.** [11 s9]

| What | Measure |
| --- | --- |
| Endpoint or gRPC method | Rate, errors, duration |
| Consumer | Processed, retried, dropped, how far behind |
| Outbox | Rows waiting, age of the oldest |
| Pool or queue | In use, waiting, errors |
| Fallback or breaker | How often, current state |

**OBS-7 · should-fix · Durations are histograms** and we look at p95 and p99. An average hides the slow ones.

## Traces

**OBS-8 · should-fix · The trace continues across every hop.** Pass `traceparent` in HTTP headers, gRPC metadata and NATS
headers. For an event it's saved with the outbox row, because the relay sends it outside the original request.
[11 s16]

**OBS-9 · blocker · Trace baggage isn't proof of anything.** Anyone can change it, so the tenant for access checks never
comes from there. [08 s59]

## Alerts

**OBS-10 · note · Alert on what users notice,** based on how quickly the error budget is used up, rather than on CPU.
Each alert says what to do. One good service level objective, such as "99.5% of sales are recorded within
1 second", is worth more than ten thresholds. [11 s28, s65]

**OBS-11 · note · Metrics lead to a decision.** The course asks for optimisation based on them: keep the graph from
before and after a change to limits, pools or queries.

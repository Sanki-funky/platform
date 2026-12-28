# Events and NATS

Contracts, publishers and consumers. The outbox rule is [DATA-3](data.md), tenant in messages is
[TEN-10](multitenancy.md). `sales-service/api/events/README.md` is the model for documenting an event.

## Contract

**EVT-1 · should-fix · Every event has a JSON Schema and an example** in the publisher's `api/events/`, plus a
line on when it's sent and who consumes it. [06 s104, 02-C s32]

**EVT-2 · should-fix · Named after a business fact in the past tense:** `purchase.received`. Not a command, and
not a table change such as `sales.row_updated`. [02-C s33]

**EVT-3 · should-fix · The usual envelope:** `eventId`, `eventType`, `schemaVersion`, `occurredAt`, `tenantId`,
and `locationId` where it applies. An event caused by another one carries a correlation ID. [02-C s33]

**EVT-4 · blocker · Changes are additive.** A new field is optional or has a default, and consumers ignore
fields they don't know. Renaming, removing, or changing a type, unit or meaning needs a new `v2` schema, with
both versions published until every consumer has moved. [06 s72]
*Look for:* a consumer that decodes events with `DisallowUnknownFields`; strict bodies are for our REST
requests, not for events.

**EVT-5 · should-fix · Enough data that consumers don't have to call back, and nothing they don't need.**
[02-C s33] Internal events stay inside the service; translate them into a public one. [05 s48]

**EVT-6 · should-fix · Large content travels as a link.** A PDF goes to Cloud Storage and the event carries its
address. [06 s101]

**EVT-7 · should-fix · No personal data unless a consumer needs it.** Events are copied and kept, so they're hard
to delete. An ID is usually enough. [05 s69, s88]

## Publishing

**EVT-8 · blocker · Business events go through JetStream.** Core NATS delivers only to whoever is listening
at that moment. It's fine for cache invalidation. [06 s82]

**EVT-9 · blocker · Mark as published only after JetStream acknowledges,** with the event ID as `Nats-Msg-Id`.
*Good example:* `PublishPending` in `sales-service/internal/adapters/postgres/outbox.go`.

**EVT-10 · should-fix · Two relays may run at once,** because every pod has one. `FOR UPDATE SKIP LOCKED` and
idempotent consumers make that safe; keep both. [05 s51, 06b s47] With two relays, order isn't guaranteed.

**EVT-11 · should-fix · One bad row mustn't hold up the rest.** The relay stops at the first failure, which is
right when NATS is down. A message that can never be sent (too large, invalid subject) needs a way out.

## Consuming

**EVT-12 · blocker · Every consumer is idempotent.** Delivery is at least once. In one transaction: insert the
event ID with `ON CONFLICT DO NOTHING`, stop if no row was added, apply the change, commit. [05 s54, 06 s63]
*Good example:* `ApplySale` in `inventory-service/internal/adapters/postgres/sales.go`.

**EVT-13 · blocker · `Nats-Msg-Id` doesn't replace that.** It only removes duplicates within 2 minutes and only
on publishing. [06 s87]

**EVT-14 · blocker · Acknowledge after the commit,** never before. Consumers use explicit ack. [06 s46, s85]

**EVT-15 · blocker · Tell temporary from permanent failures.** [06 s67]

| Failure | Answer |
| --- | --- |
| Dependency down, timeout, 5xx | Retry later with a growing delay (`NakWithDelay`) |
| Unreadable JSON, broken rule, something that will never exist | Take it out of the stream and keep it where a person will see it |
| Unknown error | Retry, but raise an alert after a number of attempts |

A bug that fails every time and is treated as temporary retries forever, and enough of them fill
`MaxAckPending` and stop the consumer. Acknowledging a failed message to get rid of it loses a sale silently.
*Good example:* `process` in `inventory-service/internal/adapters/nats`.

**EVT-16 · should-fix · Durable pull consumer with its limits set:** `AckWait` above the longest processing time,
`MaxAckPending`, and a stated `MaxDeliver`. [06 s85] The handler's own timeout is below `AckWait`, otherwise the
message is delivered again while the first attempt is still running.

**EVT-17 · blocker · Don't rely on order.** A cancellation can arrive before its sale. Handle it, or compare
versions ([DATA-24](data.md)).

**EVT-18 · blocker · Effects outside the database need protection too.** Sending an order email twice is two
deliveries. Give the provider a stable idempotency key made from our order ID, or record the attempt
before sending and check it. [06 s87]

**EVT-19 · should-fix · The same stream has the same settings everywhere.** `SALES` is created by whichever
service starts first, so changing subjects or retention in one service only makes the result depend on start
order.

**EVT-20 · note · Measure how far behind a consumer is:** pending messages and age of the oldest one. That's also
the right signal for scaling it. [06 s104, s107]

# APIs: REST, gRPC, GraphQL and the frontend

## All APIs

**API-1 · should-fix · REST follows our conventions** in
[development.md](../development.md#rest-api-conventions): camelCase, UUIDv7, `{"items": []}`, strict bodies, problem
details and status codes. Read that section when a PR touches REST; the rules below come on top of it. [ours]

**API-2 · blocker · Published APIs only change by addition.** The frontend and other services don't deploy
at the same moment as the server. Removing or renaming a field, making an optional input required, or
changing a meaning breaks them. Use a new field or a new version, and announce the end of the old one with
`Deprecation` and `Sunset` headers. [02-C s48, 06c s9]

**API-3 · should-fix · Shaped by what the user does, not by tables.** `POST /sales/{id}/cancel` rather than
`PUT /sales/{id}` with `{"status": "CANCELLED"}`: the rules stay in the service. One screen shouldn't need a call
per row. [02-C s31]

**API-4 · blocker · Errors tell the client what to do, and nothing about our insides.** No SQL, hostnames or stack
traces. Log the real error, return the general one. [ours]

## REST

**API-5 · blocker · A `POST` with an effect can be repeated safely.** A lost response makes the client or the
person at the till try again, and a second sale is recorded. Accept an `Idempotency-Key`: [06c s7, 09 s20]

| Situation | Answer |
| --- | --- |
| Same key, same body | The first response again |
| First request still running | `409` |
| Same key, different body | `422` |
| Key missing where it's required | `400` |

The key is stored with a unique constraint per tenant, in the same transaction as the effect. Creating something
with a natural unique name is protected by its unique index instead. Matters most for sales, orders and
deliveries.

**API-6 · should-fix · Lists are limited.** A default, a maximum, and a cursor for the next page. "There won't be many" isn't
a limit. *Good example:* `limit` on `GET /sales`.

**API-7 · should-fix · Methods keep their promise.** `GET` changes nothing; `PUT` and `DELETE` give the same result when
repeated. [06c s5] Creating returns `201`, accepted background work `202` with somewhere to check its status.

**API-8 · should-fix · Overload is answered quickly and clearly:** `429` when a client goes over its limit, `503` when
we're overloaded, both with `Retry-After`. [09 s38]

**API-9 · should-fix · The OpenAPI file documents each operation with** its formats, an example request and response, and
every error it returns. The course grades this per service.

## gRPC

**API-10 · blocker · Field numbers are forever.** Never change a number or type. A removed field is
`reserved` by number and name. A breaking change goes to package `v2`. [06c s17] An enum starts with
`…_UNSPECIFIED = 0`.

**API-11 · blocker · Every call has a deadline,** set by the caller, and the server respects the cancelled
context. [06c s16]

**API-12 · should-fix · Precise status codes,** because the caller decides on a retry from them. [06c s16]

| Code | Meaning | Retry? |
| --- | --- | --- |
| `INVALID_ARGUMENT`, `NOT_FOUND`, `FAILED_PRECONDITION` | It won't get better | No |
| `UNAVAILABLE`, `RESOURCE_EXHAUSTED` | Temporary | Yes, with a delay |
| `DEADLINE_EXCEEDED` | It may have been carried out | Only if idempotent |

`UNKNOWN` usually means the server returned a raw Go error.

**API-13 · should-fix · gRPC through a normal Service sticks to one pod,** because it keeps one connection open.
Use a headless Service with `round_robin` in the client, and `MaxConnectionAge` on the server so new pods get
found. [06c s18, s19]

**API-14 · note · `buf lint` and `buf breaking` in CI** catch API-10 automatically. [06c s17]

## GraphQL (reporting)

**API-15 · blocker · Authorization in every resolver.** There's a single URL, so a check on the route protects
nothing. The tenant comes from the context, never from a query argument. [06c s28]

**API-16 · should-fix · Nested fields load in batches** (DataLoader), or 20 rows make 21 queries. [06c s27]

**API-17 · should-fix · Limit depth and cost, and turn introspection off in prod.** Otherwise one query can bring
the service down. [06c s28]

**API-18 · should-fix · Read-only, from reporting's own tables.** Commands go over REST to the service that owns
them. A resolver that calls other services live defeats the projection. [ours]

**API-19 · note · Errors arrive with `200`,** so count GraphQL errors separately in the metrics. [06c s28]

## Frontend

**API-20 · blocker · The frontend decides nothing about security.** Hiding a button is for convenience; the
service checks the role itself. No secret goes into a `VITE_` variable, because those end up in the public bundle.

**API-21 · should-fix · Every request shows loading, error, empty and data.** An error offers a way forward. Old data is
marked as old rather than shown as current. [09 s31]

**API-22 · should-fix · The sale button survives a bad connection.** It's disabled while sending, and trying again sends
the same `Idempotency-Key`. A new key per click records two sales. Automatic retries are only for reads.

**API-23 · should-fix · Totals and stock come from the server.** The frontend formats cents as euros at the last step and
doesn't do its own calculations with decimals.

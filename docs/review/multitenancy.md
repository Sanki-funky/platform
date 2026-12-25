# Tenants, access and secrets

A tenant is one customer company. Leaking its data to another is the worst bug we can ship, so follow the
tenant from the request to the last query, event and cache key.

## Where the tenant comes from

**TEN-1 · blocker · Only the middleware decides the tenant.** Handlers, use cases and adapters read it from the
context. It's never taken from a body, URL or query parameter. [ours]
*Look for:* a new route without `requireTenant`, or `X-Tenant-ID` read outside the middleware (outgoing clients
may set it).

**TEN-2 · blocker · With Keycloak: the verified token is the only proof.** A header, subdomain or path is a hint
anyone can set; when it doesn't match the token, answer `403`. [08 s50] Check signature, issuer, audience and
expiry. The `X-Tenant-ID` path goes away completely and doesn't stay as a fallback.

**TEN-3 · blocker · A missing tenant stops the operation.** An empty tenant is an error, never "all tenants".

## In the database: two locks

**TEN-4 · blocker · First lock: every query filters by `tenant_id`,** including `UPDATE`, `DELETE`, subqueries, each
joined table and batch lookups by ID. [08 s18] An unguessable UUID doesn't count as a check.
The outbox relay and processed-event lookups work across tenants on purpose.

**TEN-5 · should-fix · Second lock: row-level security,** for the one query that forgets. [08 s24, s25, s38]

```sql
ALTER TABLE sales ENABLE ROW LEVEL SECURITY;
ALTER TABLE sales FORCE ROW LEVEL SECURITY;   -- also applies to the table's owner
CREATE POLICY tenant_isolation ON sales
  USING      (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid)
  WITH CHECK (tenant_id = NULLIF(current_setting('app.tenant_id', true), '')::uuid);
```

When a PR adds it, check all of these. Each one alone makes it useless or dangerous:

- The service connects with a role that isn't a superuser and has no `BYPASSRLS`. The `POSTGRES_USER` our charts
  create **is** a superuser, so the policies do nothing until there's a separate role.
- The tenant is set inside the transaction: `SELECT set_config('app.tenant_id', $1, true)`. A plain `SET` stays on
  the pooled connection and the next request inherits it.
- Without a tenant, the policy returns no rows (that's what `NULLIF` is for).
- Work that crosses tenants, such as the relay, has its own narrow role or policy.
- A test proves it: a query without the `WHERE` still returns only the tenant's own rows.

**TEN-6 · should-fix · New tables have `tenant_id UUID NOT NULL`,** first in the indexes. Uniqueness is per tenant:
`UNIQUE (tenant_id, lower(name))`. Across tenants it blocks names and reveals that others use them.

**TEN-7 · blocker · References stay inside the tenant.** An ID from the request (an ingredient in a recipe, a location
in a count) is checked to belong to the same tenant before it's saved.

## Everywhere else

**TEN-8 · blocker · Another tenant's resource is `404`,** with the same body as one that doesn't exist. `403`
confirms that it does. [08 s75]

**TEN-9 · blocker · Cache keys contain the tenant:** `tenant:{id}:recipe:{id}:{version}`. This includes in-memory
maps and the frontend's query keys. [08 s60]

**TEN-10 · blocker · Messages carry the tenant** in their content, and the consumer puts it in the context
before doing anything. There's no token on this path. It also holds for scheduled jobs, retries and replays from a
dead-letter queue. [08 s56, s57]

**TEN-11 · should-fix · One tenant can't use up everything.** Request limits per tenant, a maximum for imports and
reports, and heavy work in its own queue. [08 s64]

**TEN-12 · should-fix · Every new endpoint gets an isolation test:** tenant A creates, tenant B gets `404` on `GET`,
`PUT` and `DELETE`, and A's resource is unchanged. For lists, B sees nothing of A's. Ideally the endpoints come
from the OpenAPI file, so none is forgotten. [08 s75]

**TEN-13 · note · A tenant can leave.** Anything new that stores tenant data can also be exported and deleted by
tenant, including reporting's copies and files in Cloud Storage. [08 s92, s98]

**TEN-14 · note · No special cases per customer** in code, tables or columns. Plans differ through settings and
limits. [08 s23]

## Roles and locations

**TEN-15 · blocker · The service checks the role** (owner, shift lead, bartender) for every operation, in addition
to the gateway and whatever the UI hides. Membership in the tenant isn't enough to approve an order. No matching rule
means no access.

**TEN-16 · blocker · A location belongs to the tenant and the user may use it.** `locationId` comes from the client,
so it's checked like any other ID.

**TEN-17 · blocker · When the check itself fails, access is denied.** Limits and counters may let requests
through during an outage; permissions, payments and orders may not. [10 s36] A cached membership has a short, stated
lifetime, so a removed employee loses access.

## Secrets and input

**TEN-18 · blocker · No secret in Git, an image, a ConfigMap, `values.yaml`, a log or an error.** Our repos are
public, so a committed secret is replaced, not just deleted. Local defaults such as `sales:sales@localhost` are
fine. [06b s50]

**TEN-19 · blocker · Input from outside is hostile:** size limits on bodies and lists, content escaped in emails and
PDFs, no server request to an address a user supplied, no user input in a file path.

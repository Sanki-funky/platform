# Known gaps

What `main` doesn't do yet, as of 28 December 2026. Reviewers skip these, unless a PR makes one worse. The PR that
closes a gap deletes its line.

- `POST /sales` has no `Idempotency-Key`, so a retry records a second sale (API-5)
- `POST /tenants` has none either, so a retry creates a second company, with no sales or stock (API-5)
- The tenant comes from a header anyone can set, until Keycloak (TEN-2)
- No row-level security; it also needs a database role that isn't a superuser (TEN-5)
- No roles, and `locationId` isn't checked against the tenant (TEN-15, TEN-16)
- `/metrics` and `/health/ready` are reachable through the gateway (K8S-8, RES-15)
- Inventory's consumer: no dead-letter queue, unknown errors retry forever, no jitter (EVT-15, RES-5)
- Sales calls catalog 1 + n times per sale, without a circuit breaker (DATA-9, RES-7)
- Old `outbox` and `processed_events` rows aren't deleted (DATA-15)
- Ingredients, products and stock lists have no limit (API-6)
- `GET /locations` stops at 100 without a cursor, and nothing limits how many a company adds (API-6)
- No tracing, and no metrics for the outbox or consumer (OBS-6, OBS-8)
- No NetworkPolicy, PodDisruptionBudget or autoscaler (K8S-6, K8S-8, K8S-9)
- gRPC between inventory and catalog isn't deployed yet (API-13)
- Actions are pinned to tags; no `buf` or OpenAPI breaking-change checks (CI-4, API-14)
- No ADRs (CODE-19)

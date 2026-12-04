# ADR 0002: Move background jobs to Solid Queue

- **Status:** Accepted for staged adoption; production cutover requires the operational checks in [the runbook](../solid-queue.md).
- **Scope:** Active Job, worker deployment and recurring jobs. Redis infrastructure destruction is a separate change.

## Decision

Use Solid Queue on the primary PostgreSQL database, with normal application
migrations and a dedicated worker deployment. Preserve the existing queues and
DfE Analytics integration. Use the supported recurring cleanup task to remove
successful jobs after one day. Exclude queue models from analytics collection.

Retain Sidekiq as the default in deployed environments until an operator selects
`JOB_QUEUE_ADAPTER=solid_queue`. This permits schema preparation and draining
old ready, scheduled, retry and dead work without pretending that changing the
adapter migrates existing jobs. Development defaults to Solid Queue; ordinary
tests use the Active Job test adapter.

## Consequences

Redis is no longer needed by jobs after cutover, but remains provisioned for
draining and rollback. Postgres carries additional polling, job storage and
connections. A separate queue database is recommended upstream, but using the
existing database keeps provisioning/migrations simple; revisit if measured load
or isolation requirements warrant it.

Retries are governed by Active Job rather than Sidekiq's fallback policy.
Failed jobs need operator review and bounded retention. Job arguments now enter
Postgres backups and must not enter analytics exports. Worker liveness,
backlog and cleanup require monitoring independent of web readiness.

See the runbook for schedules, capacity, cutover, rollback and Redis retirement.

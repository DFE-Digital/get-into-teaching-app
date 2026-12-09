# ADR 0002: Move background jobs to Solid Queue

- **Status:** Accepted; adopted in all environments. Redis infrastructure retirement is configured in Terraform. Operational checks are in [the runbook](../solid-queue.md).
- **Scope:** Active Job, worker deployment, recurring jobs and the subsequent Redis infrastructure retirement.

## Decision

Use Solid Queue on the primary PostgreSQL database, with normal application
migrations and a dedicated worker deployment. Preserve the existing queues and
DfE Analytics integration. Use the supported recurring cleanup task to remove
successful jobs after one day. Exclude queue models from analytics collection.

Sidekiq was retained as the default in deployed environments until each was
cut over, which allowed schema preparation and draining of old ready, scheduled,
retry and dead work without pretending that changing the adapter migrates
existing jobs. That cutover is complete and Sidekiq has been removed; ordinary
tests use the Active Job test adapter.

## Consequences

Jobs no longer use Redis. Terraform no longer declares the Redis infrastructure;
applying the change destroys those resources. Postgres carries additional
polling, job storage and connections. A separate queue database is recommended
upstream, but using the existing database keeps provisioning/migrations simple;
revisit if measured load or isolation requirements warrant it.

Retries are governed by Active Job rather than Sidekiq's fallback policy.
Failed jobs need operator review and bounded retention. Job arguments now enter
Postgres backups and must not enter analytics exports. Worker liveness,
backlog and cleanup require monitoring independent of web readiness.

See the runbook for schedules, capacity, cutover, rollback and monitoring.

# Solid Queue migration and operations

## Architecture

Solid Queue uses the primary PostgreSQL database, with its own `solid_queue_*`
tables managed by normal Rails migrations. Solid Cache eviction and cache clears
do not affect these tables. Queue arguments may contain personal data, including
analytics payloads: database and backup access/retention rules apply. Queue models
are excluded from DfE Analytics; exclude these tables from any external Airbyte
replication/publication before cutover too.

Solid Queue is the only Active Job backend in every environment. Tests use
Active Job's test adapter.

`bin/worker` starts the selected backend. For Solid Queue it sets `DB_POOL=7`
unless overridden and executes `bin/jobs`, which starts one worker process with
five threads, plus dispatcher and scheduler processes. All queues are consumed
(`default`, `mailers`, `dfe_analytics`, and maintenance tasks) without introducing
strict queue priority. Budget connections across all child processes, web pods
and replicas before increasing concurrency. The dispatcher and scheduler have
their own process pools. Web pools remain unchanged unless `DB_POOL` is set.
Do not also set `SOLID_QUEUE_IN_PUMA` in a dedicated-worker deployment.

The worker keeps the existing AKS workload identity for BigQuery access.
`bin/worker` uses `exec` so Kubernetes termination reaches the supervisor.
Confirm the platform's termination grace period against real job durations.
Solid Queue's default graceful wait is five seconds; interrupted jobs can be
returned to the queue or marked failed depending on how the process terminates.
Jobs with external side effects must tolerate retries; this is not exactly-once
delivery.

## Schedules and retention

`config/recurring.yml` schedules finished-job cleanup every hour at minute 12.
Successful jobs are retained for one day, then deleted in batches through
`SolidQueue::Job.clear_finished_in_batches`. Pending, scheduled and failed jobs
are not deleted. Leave the scheduler enabled even when analytics is disabled.
PostgreSQL autovacuum must keep up so deleted space can be reused.

The production Rails environment also schedules
`DfE::Analytics::EntityTableCheckJob` daily at 00:30 UTC, on `dfe_analytics`.
Confirm the old deployed registration, timezone and desired environment scope
before enabling the new scheduler: do not infer them solely from the old
`config/schedule.yml`. Other Rails environments receive cleanup only.

Application jobs retry errors three times using Active Job's polynomial backoff.
DfE Analytics retains its own five-attempt policy and delayed delivery during
maintenance windows. Solid Queue does not add Sidekiq's fallback retries once
Active Job retries are exhausted. Framework jobs without an explicit retry
policy remain failed until an operator retries them; confirm any live mailer
requirements before cutover. Failures are retained for investigation, not
silently deleted. Agree a retention limit and an owner for reviewing/retrying/
discarding failed analytics work before production enablement.

## Cutover history and remaining cleanup

The environments were moved from Sidekiq to Solid Queue in stages. For each,
the Sidekiq queues, busy jobs, scheduled, retry and dead sets and recurring
registrations were inventoried and reconciled before the switch, then the
Solid Queue worker, dispatcher and scheduler were verified with
`bin/rails queue:status`. Sidekiq, its Redis initializer, the Redis healthcheck
field and the old schedule have since been removed from the application.

Redis infrastructure (the `redis-cache` and `redis-cache-store` Terraform
modules, `deploy_redis_cache`) is not used by the application and is not
removed by this change. Remove it only in a separately approved change.

Rollback to Sidekiq is no longer possible by configuration: it requires
restoring the removed code, gems and schedule from version control and
coordinating producers and workers. Do not truncate or drop queue tables.

## Monitoring and recovery

`bin/rails queue:status` reports ready counts by queue, oldest ready/failed
timestamps, failed/scheduled counts, old successful jobs awaiting cleanup, and
process kinds/heartbeats without exposing payloads. Run it against each
environment; a healthy web database check alone does not establish worker health.

Alert on increasing queue age/backlog, failed executions, missing worker/
dispatcher/scheduler heartbeats, and old successful jobs accumulating after
cleanup should have run. Monitor database size, pool waits and connections.
Wire these alerts into the platform monitoring before production enablement.
Normal execution errors use Rails/Active Job and existing Sentry reporting;
internal Solid Queue thread errors use `Rails.error.report`.

Inspect failures via an authorised Rails console, avoiding payloads in logs:

```ruby
SolidQueue::FailedExecution.order(:id).pluck(:id, :job_id, :created_at)
failure = SolidQueue::FailedExecution.find(failure_id)
failure.retry # only after checking whether side effects already happened
# Or, after explicit approval to abandon that work:
failure.discard
```

Manual successful-job cleanup uses the same supported API as the recurring task:

```ruby
SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)
```

Do not truncate queue tables to clear failures or reclaim space.

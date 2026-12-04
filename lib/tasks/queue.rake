namespace :queue do
  desc "Report Solid Queue backlog, failures, retention and process heartbeats (no job arguments)"
  task status: :environment do
    puts JSON.pretty_generate(
      adapter: Rails.application.config.active_job.queue_adapter,
      ready: SolidQueue::ReadyExecution.group(:queue_name).count,
      oldest_ready_at: SolidQueue::ReadyExecution.minimum(:created_at),
      scheduled: SolidQueue::ScheduledExecution.count,
      failed: SolidQueue::FailedExecution.count,
      oldest_failed_at: SolidQueue::FailedExecution.minimum(:created_at),
      finished_awaiting_cleanup: SolidQueue::Job.clearable.count,
      processes: SolidQueue::Process.order(:id).pluck(:kind, :last_heartbeat_at),
    )
  end
end

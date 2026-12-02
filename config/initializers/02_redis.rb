if ENV["REDIS_URL"].blank? && Rails.application.config.x.vcap_services.present?
  redis_url = Rails.application.config.x.vcap_services.dig \
    "redis", 0, "credentials", "uri"

  ENV["REDIS_URL"] = redis_url if redis_url.present?
end

REDIS = ConnectionPool.new(size: ENV["RAILS_MAX_THREADS"] || 5) do
  Redis.new(url: ENV["REDIS_URL"] || "")
end

database_task = defined?(Rake) && Rake.application.top_level_tasks.any? { |task| task.start_with?("db:") }

if !database_task && Rails.application.config.active_job.queue_adapter == :sidekiq && ENV["REDIS_URL"].present? && REDIS.with(&:ping) != "PONG"
  raise "Cannot connect to Redis"
end

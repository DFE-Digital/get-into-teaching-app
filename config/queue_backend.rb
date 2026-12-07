module QueueBackend
  def self.adapter
    default = ENV.fetch("RAILS_ENV", ENV.fetch("RACK_ENV", "development")) == "development" ? "solid_queue" : "sidekiq"
    adapter = ENV.fetch("JOB_QUEUE_ADAPTER", default)
    raise ArgumentError, "JOB_QUEUE_ADAPTER must be sidekiq or solid_queue" unless %w[sidekiq solid_queue].include?(adapter)

    adapter.to_sym
  end
end

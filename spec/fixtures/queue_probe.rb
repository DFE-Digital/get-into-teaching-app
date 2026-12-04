require_relative "../../config/environment"

raise "Queue probe must only run in the test environment" unless Rails.env.test?

class QueueProbeJob < ActiveJob::Base # rubocop:disable Rails/ApplicationJob
  self.queue_adapter = :solid_queue

  class RetryableError < StandardError; end

  retry_on RetryableError, wait: 1.second, attempts: 2

  def perform(path, outcome = "success")
    File.open(path, "a") { |file| file.puts("#{queue_name}:#{executions}:#{outcome}") }
    raise RetryableError, "retry probe" if outcome == "retry" && executions == 1
    raise "failure probe" if outcome == "fail"
  end
end

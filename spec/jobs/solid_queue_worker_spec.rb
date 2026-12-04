require "rails_helper"
require "tmpdir"
require_relative "../fixtures/queue_probe"

RSpec.describe "Solid Queue worker", type: :job do
  self.use_transactional_tests = false

  it "executes all queues, dispatches delayed retries and retains exhausted failures in a separate process" do
    Dir.mktmpdir("queue-probe") do |directory|
      output = File.join(directory, "executions")
      log = File.join(directory, "worker.log")
      jobs = %w[default mailers dfe_analytics].map do |queue|
        QueueProbeJob.set(queue: queue).perform_later(output)
      end
      jobs << QueueProbeJob.set(wait: 1.second).perform_later(output, "retry")
      jobs << QueueProbeJob.perform_later(output, "fail")

      pid = Process.spawn(
        { "RAILS_ENV" => "test", "DB_POOL" => "7", "SUPPRESS_DFE_ANALYTICS_INIT" => "1" },
        RbConfig.ruby, "-r", Rails.root.join("spec/fixtures/queue_probe.rb").to_s,
        Rails.root.join("bin/jobs").to_s, "--skip-recurring",
        out: log, err: %i[child out]
      )

      begin
        deadline = Process.clock_gettime(Process::CLOCK_MONOTONIC) + 60
        loop do
          break if File.exist?(output) && File.readlines(output).size == 6 &&
            SolidQueue::FailedExecution.joins(:job).where(solid_queue_jobs: { active_job_id: jobs.last.job_id }).exists?

          raise "Worker did not complete probe jobs:\n#{File.read(log)}" if Process.clock_gettime(Process::CLOCK_MONOTONIC) > deadline

          sleep 0.2
        end

        expect(File.readlines(output, chomp: true)).to contain_exactly(
          "default:1:success", "mailers:1:success", "dfe_analytics:1:success",
          "default:1:retry", "default:2:retry", "default:1:fail"
        )
      ensure
        Process.kill("TERM", pid)
        Process.wait(pid)
        SolidQueue::Job.where(class_name: "QueueProbeJob").destroy_all
      end
    end
  end
end

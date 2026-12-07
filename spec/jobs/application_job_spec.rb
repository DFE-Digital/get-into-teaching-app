require "rails_helper"

RSpec.describe ApplicationJob, type: :job do
  let(:job_class) do
    stub_const("RetryProbeJob", Class.new(described_class) do
      def perform
        raise StandardError, "retry probe"
      end
    end)
  end

  it "schedules a retry using a Rails-supported backoff" do
    expect { job_class.perform_now }.to have_enqueued_job(job_class)
  end

  it "surfaces the failure after the third attempt" do
    job = job_class.new
    job.executions = 2
    job.exception_executions = { "[StandardError]" => 2 }

    expect { job.perform_now }.to raise_error(StandardError, "retry probe")
  end
end

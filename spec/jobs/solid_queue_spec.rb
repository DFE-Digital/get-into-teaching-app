require "rails_helper"

RSpec.describe "Solid Queue configuration and retention", type: :job do
  it "keeps ordinary specs on the test adapter" do
    expect(ActiveJob::Base.queue_adapter).to be_a(ActiveJob::QueueAdapters::TestAdapter)
  end

  it "enqueues analytics through Active Job on its existing queue" do
    expect {
      DfE::Analytics::SendEvents.perform_later([])
    }.to have_enqueued_job(DfE::Analytics::SendEvents).on_queue("dfe_analytics")
  end

  it "retains successful jobs for one day" do
    expect(SolidQueue.preserve_finished_jobs?).to be(true)
    expect(SolidQueue.clear_finished_jobs_after).to eq(1.day)
  end

  it "excludes all queue models from analytics collection" do
    Rails.application.eager_load!

    models = SolidQueue::Record.descendants.reject(&:abstract_class?)
    expect(models).not_to be_empty
    expect(models).to all(satisfy { |model| DfE::Analytics.config.excluded_models_proc.call(model) })
    expect(DfE::Analytics.config.excluded_models_proc.call(UserFeedback)).to be_falsey
  end

  it "blocklists every column of every Solid Queue table" do
    connection = ActiveRecord::Base.connection
    tables = connection.tables.grep(/\Asolid_queue_/)
    blocklist = Rails.application.config_for(:analytics_blocklist)

    expect(tables).not_to be_empty
    tables.each do |table|
      expect(blocklist.fetch(table.to_sym)).to match_array(connection.columns(table).map(&:name))
    end
  end

  it "keeps the production analytics schedule in UTC" do
    task = Rails.application.config_for(:recurring, env: :production).send_entity_table_checks_to_bigquery

    expect(task[:class]).to eq("DfE::Analytics::EntityTableCheckJob")
    expect(task[:queue]).to eq("dfe_analytics")
    expect(task[:schedule]).to eq("30 0 * * * UTC")
  end

  it "configures successful-job cleanup in every supported environment" do
    %i[development test production rolling preprod].each do |environment|
      task = Rails.application.config_for(:recurring, env: environment).clear_solid_queue_finished_jobs

      expect(task[:command]).to eq("SolidQueue::Job.clear_finished_in_batches(sleep_between_batches: 0.3)")
      expect(task[:schedule]).to eq("every hour at minute 12")
    end
  end

  it "does not schedule analytics checks in development or tests" do
    %i[development test].each do |environment|
      expect(Rails.application.config_for(:recurring, env: environment)).not_to have_key(:send_entity_table_checks_to_bigquery)
    end
  end

  describe "finished-job cleanup" do
    let(:attributes) { { queue_name: "default", class_name: "TrackPageModificationsJob" } }

    it "removes only old successes, including their recurring execution records" do
      old = SolidQueue::Job.create!(**attributes, finished_at: 2.days.ago)
      recent = SolidQueue::Job.create!(**attributes, finished_at: 1.hour.ago)
      pending = SolidQueue::Job.create!(**attributes)
      scheduled = SolidQueue::Job.create!(**attributes, scheduled_at: 1.day.from_now)
      failed = SolidQueue::Job.create!(**attributes)
      SolidQueue::FailedExecution.create!(job: failed, error: {})
      SolidQueue::RecurringExecution.create!(job: old, task_key: "test-cleanup", run_at: 2.days.ago)

      SolidQueue::Job.clear_finished_in_batches(batch_size: 1)

      expect(SolidQueue::Job.where(id: old.id)).not_to exist
      expect(SolidQueue::RecurringExecution.where(job_id: old.id)).not_to exist
      expect(SolidQueue::Job.where(id: [recent.id, pending.id, scheduled.id, failed.id]).count).to eq(4)
      expect(SolidQueue::FailedExecution.where(job_id: failed.id)).to exist
    end
  end
end

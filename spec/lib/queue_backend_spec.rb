require "rails_helper"

RSpec.describe QueueBackend do
  describe ".adapter" do
    before { allow(ENV).to receive(:fetch).and_call_original }

    it "defaults to Sidekiq in production for a staged cutover" do
      allow(ENV).to receive(:fetch).with("RAILS_ENV", "development").and_return("production")
      allow(ENV).to receive(:fetch).with("JOB_QUEUE_ADAPTER", "sidekiq").and_return("sidekiq")

      expect(described_class.adapter).to eq(:sidekiq)
    end

    it "defaults to Solid Queue in development" do
      allow(ENV).to receive(:fetch).with("RAILS_ENV", "development").and_return("development")
      allow(ENV).to receive(:fetch).with("JOB_QUEUE_ADAPTER", "solid_queue").and_return("solid_queue")

      expect(described_class.adapter).to eq(:solid_queue)
    end

    it "supports enabling Solid Queue explicitly" do
      allow(ENV).to receive(:fetch).with("JOB_QUEUE_ADAPTER", anything).and_return("solid_queue")

      expect(described_class.adapter).to eq(:solid_queue)
    end

    it "rejects an invalid adapter instead of silently falling back" do
      allow(ENV).to receive(:fetch).with("JOB_QUEUE_ADAPTER", anything).and_return("typo")

      expect { described_class.adapter }.to raise_error(ArgumentError, /JOB_QUEUE_ADAPTER/)
    end
  end
end

require "rails_helper"
require "rake"

RSpec.describe "Redis initialization" do # rubocop:disable RSpec/DescribeClass
  let(:pool) { instance_double(ConnectionPool) }

  before do
    hide_const("REDIS")
    allow(ConnectionPool).to receive(:new).and_return(pool)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("REDIS_URL").and_return("redis://127.0.0.1:1")
    allow(Rails.application.config.active_job).to receive(:queue_adapter).and_return(:sidekiq)
    allow(Rake.application).to receive(:top_level_tasks).and_return([])
  end

  def initialize_redis
    load Rails.root.join("config/initializers/02_redis.rb")
  end

  it "does not connect to Redis during database preparation" do
    allow(Rake.application).to receive(:top_level_tasks).and_return(["db:prepare"])

    expect(pool).not_to receive(:with)
    initialize_redis
  end

  it "does not connect to Redis during database migrations" do
    allow(Rake.application).to receive(:top_level_tasks).and_return(["db:migrate"])

    expect(pool).not_to receive(:with)
    initialize_redis
  end

  it "does not connect to Redis when Solid Queue is selected" do
    allow(Rails.application.config.active_job).to receive(:queue_adapter).and_return(:solid_queue)

    expect(pool).not_to receive(:with)
    initialize_redis
  end

  it "still checks Redis when booting a Sidekiq-backed application" do
    allow(pool).to receive(:with).and_return("PONG")

    initialize_redis

    expect(pool).to have_received(:with)
  end

  it "still reports an unavailable Redis during Sidekiq-backed startup" do
    allow(pool).to receive(:with).and_raise(Redis::CannotConnectError)

    expect { initialize_redis }.to raise_error(Redis::CannotConnectError)
  end
end

require "rails_helper"
require "middleware/content_page_cache"

describe Middleware::ContentPageCache do
  let(:path) { "/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme" }
  let(:live_response) { [200, {}, ["Live CMS content"]] }
  let(:cached_response) { [200, {}, ["Stale Markdown content"]] }
  let(:app) { ->(_env) { live_response } }
  let(:static) { instance_double(ActionDispatch::Static, call: cached_response) }
  let(:middleware) { described_class.new(app, Rails.root.join("public/cached_pages")) }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("CONTENTFUL_ENABLED").and_return("true")
    allow(ActionDispatch::Static).to receive(:new).and_return(static)
  end

  it "bypasses existing static content for the selected page" do
    expect(middleware.call(Rack::MockRequest.env_for(path))).to eq(live_response)
    expect(static).not_to have_received(:call)
  end

  it "preserves static serving for other pages" do
    expect(middleware.call(Rack::MockRequest.env_for("/help-and-support"))).to eq(cached_response)
  end

  it "never serves a static preview file, even when the feature is disabled" do
    allow(ENV).to receive(:[]).with("CONTENTFUL_ENABLED").and_return("false")

    expect(middleware.call(Rack::MockRequest.env_for("/internal/contentful/preview#{path}"))).to eq(live_response)
    expect(static).not_to have_received(:call)
  end

  it "preserves static serving when the feature is disabled" do
    allow(ENV).to receive(:[]).with("CONTENTFUL_ENABLED").and_return("false")

    expect(middleware.call(Rack::MockRequest.env_for(path))).to eq(cached_response)
  end

  it "bypasses static physics content only when subject migration is enabled" do
    allow(ENV).to receive(:[]).with("CONTENTFUL_SUBJECTS_ENABLED").and_return("false")
    env = Rack::MockRequest.env_for("/life-as-a-teacher/explore-subjects/physics")

    expect(middleware.call(env)).to eq(cached_response)
    allow(ENV).to receive(:[]).with("CONTENTFUL_SUBJECTS_ENABLED").and_return("true")
    expect(middleware.call(env)).to eq(live_response)
  end
end

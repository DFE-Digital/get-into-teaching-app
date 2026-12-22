require "rails_helper"

describe Cms::ContentfulClient do
  around do |example|
    VCR.configure { |config| config.ignore_hosts("cdn.contentful.com", "preview.contentful.com") }
    example.run
  ensure
    VCR.configure { |config| config.unignore_hosts("cdn.contentful.com", "preview.contentful.com") }
  end

  let(:path) { "/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme" }
  let(:fields) do
    { "path" => path, "title" => "Pension", "description" => "Pension description", "body" => "Pension body" }
  end
  let(:query) do
    { "content_type" => "contentPage", "fields.path" => path, "include" => "0", "limit" => "2" }
  end

  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("CONTENTFUL_SPACE_ID").and_return("test-space")
    allow(ENV).to receive(:fetch).with("CONTENTFUL_ENVIRONMENT", "master").and_return("test-environment")
    allow(ENV).to receive(:fetch).with("CONTENTFUL_DELIVERY_TOKEN").and_return("delivery-token")
    allow(ENV).to receive(:fetch).with("CONTENTFUL_PREVIEW_TOKEN").and_return("preview-token")
  end

  it "uses the delivery host and token by default" do
    request = stub_request(:get, "https://cdn.contentful.com/spaces/test-space/environments/test-environment/entries")
      .with(query: query, headers: { "Authorization" => "Bearer delivery-token" })
      .to_return(body: { "items" => [{ "fields" => fields }] }.to_json, headers: { "Content-Type" => "application/json" })

    expect(described_class.new.find_page(path).body).to eq("Pension body")
    expect(request).to have_been_requested
    expect(ENV).not_to have_received(:fetch).with("CONTENTFUL_PREVIEW_TOKEN")
  end

  it "uses the preview host and token only when explicitly requested" do
    request = stub_request(:get, "https://preview.contentful.com/spaces/test-space/environments/test-environment/entries")
      .with(query: query, headers: { "Authorization" => "Bearer preview-token" })
      .to_return(body: { "items" => [{ "fields" => fields }] }.to_json, headers: { "Content-Type" => "application/json" })

    expect(described_class.new(preview: true).find_page(path).body).to eq("Pension body")
    expect(request).to have_been_requested
    expect(ENV).not_to have_received(:fetch).with("CONTENTFUL_DELIVERY_TOKEN")
  end

  it "does not fall back to the delivery token if preview credentials are missing" do
    allow(ENV).to receive(:fetch).with("CONTENTFUL_PREVIEW_TOKEN").and_raise(KeyError)

    expect { described_class.new(preview: true) }.to raise_error(KeyError)
    expect(ENV).not_to have_received(:fetch).with("CONTENTFUL_DELIVERY_TOKEN")
  end
end

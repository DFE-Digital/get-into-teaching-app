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

  context "with a subject page" do
    let(:path) { "/life-as-a-teacher/explore-subjects/physics" }
    let(:payload) { JSON.parse(File.read(Rails.root.join("spec/fixtures/files/contentful/physics.json"))) }
    let(:entry) { payload.fetch("items").first }

    it "queries the subject content type and maps its structured sections" do
      entry["fields"]["body"] = "Legacy body must not replace the curriculum"
      request = stub_request(:get, "https://cdn.contentful.com/spaces/test-space/environments/test-environment/entries")
        .with(query: query.merge("content_type" => "subjectPage", "include" => "1"), headers: { "Authorization" => "Bearer delivery-token" })
        .to_return(body: payload.to_json, headers: { "Content-Type" => "application/json" })

      page = described_class.new.find_page(path)

      expect(page).to be_a(Cms::SubjectPage)
      expect(page.body).to include("national curriculum for physics")
      expect(page.body).not_to include("Legacy body")
      expect(page.why_teach).to include("artificial intelligence")
      expect(page.introduction).to include("smallest particle")
      expect(request).to have_been_requested
    end

    it "fails explicitly if a required subject section is absent" do
      entry["fields"].delete("whyTeach")
      stub_request(:get, "https://cdn.contentful.com/spaces/test-space/environments/test-environment/entries")
        .with(query: query.merge("content_type" => "subjectPage", "include" => "1"))
        .to_return(body: payload.to_json, headers: { "Content-Type" => "application/json" })

      expect { described_class.new.find_page(path) }.to raise_error(KeyError, /whyTeach/)
    end

    context "with English linked sections" do
      let(:path) { "/life-as-a-teacher/explore-subjects/english" }
      let(:payload) { JSON.parse(File.read(Rails.root.join("spec/fixtures/files/contentful/english.json"))) }

      before do
        stub_request(:get, "https://cdn.contentful.com/spaces/test-space/environments/test-environment/entries")
          .with(query: query.merge("content_type" => "subjectPage", "include" => "1"))
          .to_return(body: ->(_request) { payload.to_json }, headers: { "Content-Type" => "application/json" })
      end

      it "resolves included sections for the shared subject model" do
        page = described_class.new.find_page(path)

        expect(page.curriculum_sections.first.heading).to eq("Teaching media studies")
        expect(page.curriculum_sections.first.body).to include("train as a media studies teacher")
        expect(page.additional_sections).to be_empty
      end

      it "fails explicitly if a referenced section is unpublished or missing" do
        payload.delete("includes")

        expect { described_class.new.find_page(path) }.to raise_error(Cms::SubjectPage::UnresolvedSection, /english-media-studies/)
      end

      it "rejects references to an unsupported content type" do
        payload.fetch("includes").fetch("Entry").first["sys"]["contentType"]["sys"]["id"] = "contentPage"

        expect { described_class.new.find_page(path) }.to raise_error(Cms::SubjectPage::UnresolvedSection, /Expected subjectSection/)
      end
    end
  end
end

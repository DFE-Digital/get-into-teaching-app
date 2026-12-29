require "rails_helper"

describe Cms::Provider do
  before do
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("CMS_PROVIDER", "contentful").and_return(provider)
    allow(ENV).to receive(:fetch).with("ORCHARD_URL").and_return("https://orchard.example.com")
  end

  context "when the provider is contentful" do
    let(:provider) { "contentful" }

    it "uses Contentful, including for preview" do
      allow(Cms::ContentfulClient).to receive(:new)

      described_class.client(preview: true)

      expect(Cms::ContentfulClient).to have_received(:new).with(preview: true)
      expect(described_class).to be_preview_supported
    end
  end

  context "when the provider is orchard_core" do
    let(:provider) { "orchard_core" }

    it "uses the OrchardCore client, which has no preview yet" do
      expect(described_class.client).to be_a(Cms::OrchardCoreClient)
      expect(described_class).not_to be_preview_supported
      expect { described_class.client(preview: true) }.to raise_error(Cms::Provider::PreviewUnsupported)
    end
  end

  context "when the provider is strapi" do
    let(:provider) { "strapi" }

    it "uses the Strapi client, including for preview" do
      allow(Cms::StrapiClient).to receive(:new)

      described_class.client(preview: true)

      expect(Cms::StrapiClient).to have_received(:new).with(preview: true)
      expect(described_class).to be_preview_supported
    end
  end

  context "when the provider is unknown" do
    let(:provider) { "nope" }

    it "fails loudly" do
      expect { described_class.client }.to raise_error(ArgumentError, /CMS_PROVIDER/)
    end
  end
end

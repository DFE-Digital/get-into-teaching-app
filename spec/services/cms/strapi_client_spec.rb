require "rails_helper"

describe Cms::StrapiClient do
  around do |example|
    VCR.turned_off { example.run }
  end

  subject(:client) { described_class.new(base_url: "https://strapi.example.com/", token: "api-token", preview: preview) }

  let(:preview) { false }
  let(:page_path) { "/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme" }
  let(:subject_path) { "/life-as-a-teacher/explore-subjects/english" }

  def stub_strapi(url, data:, query:)
    stub_request(:get, "https://strapi.example.com#{url}")
      .with(query: query)
      .to_return(body: { data: data }.to_json, headers: { "Content-Type" => "application/json" })
  end

  describe "a standard page" do
    let(:item) do
      {
        "documentId" => "abc",
        "path" => page_path,
        "title" => "Pension",
        "heading" => nil,
        "description" => "Pension description",
        "noindex" => true,
        "body" => "Pension body",
      }
    end
    let(:query) do
      { "filters[path][$eq]" => page_path, "pagination[limit]" => "2" }
    end

    it "queries published content by path without credentials" do
      request = stub_strapi("/api/content-pages", data: [item], query: query)
        .with { |req| req.headers["Authorization"].nil? }

      page = client.find_page(page_path)

      expect(request).to have_been_requested
      expect(page).to have_attributes(
        path: page_path,
        body: "Pension body",
        frontmatter: include("title" => "Pension", "heading" => "Pension", "noindex" => true),
      )
    end

    it "raises PageNotFound when nothing is published at the path" do
      stub_strapi("/api/content-pages", data: [], query: query)

      expect { client.find_page(page_path) }.to raise_error(Cms::ContentfulClient::PageNotFound)
    end

    it "raises DuplicatePath when several items share the path" do
      stub_strapi("/api/content-pages", data: [item, item], query: query)

      expect { client.find_page(page_path) }.to raise_error(Cms::ContentfulClient::DuplicatePath)
    end

    context "when previewing" do
      let(:preview) { true }

      it "asks for drafts using the API token" do
        request = stub_strapi("/api/content-pages", data: [item], query: query.merge("status" => "draft"))
          .with(headers: { "Authorization" => "Bearer api-token" })

        client.find_page(page_path)

        expect(request).to have_been_requested
      end
    end
  end

  describe "a subject page" do
    let(:item) do
      {
        "path" => subject_path,
        "title" => "Become an English teacher",
        "heading" => nil,
        "description" => "Description",
        "noindex" => false,
        "introduction" => "Intro",
        "whyTeach" => "Why",
        "pupilFutures" => nil,
        "curriculum" => "Curriculum",
        "degreeExamples" => "Degrees",
        "curriculumSections" => [
          { "documentId" => "abc", "key" => "media-studies", "heading" => "Media", "body" => "Media body" },
        ],
        "additionalSections" => [],
      }
    end
    let(:query) do
      {
        "filters[path][$eq]" => subject_path,
        "pagination[limit]" => "2",
        "populate[curriculumSections]" => "true",
        "populate[additionalSections]" => "true",
      }
    end

    it "populates and maps the item and its sections onto Cms::SubjectPage" do
      stub_strapi("/api/subject-pages", data: [item], query: query)

      page = client.find_page(subject_path)

      expect(page).to be_a(Cms::SubjectPage)
      expect(page).to have_attributes(body: "Curriculum", introduction: "Intro", pupil_futures: "", additional_sections: [])
      expect(page.curriculum_sections.map { |section| [section.key, section.heading, section.body] })
        .to eq([["media-studies", "Media", "Media body"]])
    end
  end
end

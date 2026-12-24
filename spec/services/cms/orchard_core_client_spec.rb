require "rails_helper"

describe Cms::OrchardCoreClient do
  around do |example|
    VCR.turned_off { example.run }
  end

  subject(:client) { described_class.new(base_url: "https://orchard.example.com/git/") }

  let(:endpoint) { "https://orchard.example.com/git/api/graphql" }
  let(:page_path) { "/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme" }
  let(:subject_path) { "/life-as-a-teacher/explore-subjects/english" }

  def stub_graphql(data: nil, errors: nil)
    stub_request(:post, endpoint)
      .to_return(body: { data: data, errors: errors }.compact.to_json, headers: { "Content-Type" => "application/json" })
  end

  describe "a standard page" do
    let(:item) do
      {
        "displayText" => "Pension",
        "path" => page_path,
        "heading" => nil,
        "description" => "Pension description",
        "noindex" => true,
        "body" => { "markdown" => "Pension body" },
      }
    end

    it "queries by path and maps the item onto Cms::Page" do
      request = stub_graphql(data: { "contentPage" => [item] })
        .with { |req| JSON.parse(req.body).fetch("variables") == { "path" => page_path } }

      page = client.find_page(page_path)

      expect(request).to have_been_requested
      expect(page).to have_attributes(
        path: page_path,
        body: "Pension body",
        frontmatter: include("title" => "Pension", "heading" => "Pension", "noindex" => true),
      )
    end

    it "raises PageNotFound when nothing is published at the path" do
      stub_graphql(data: { "contentPage" => [] })

      expect { client.find_page(page_path) }.to raise_error(Cms::ContentfulClient::PageNotFound)
    end

    it "raises DuplicatePath when several items share the path" do
      stub_graphql(data: { "contentPage" => [item, item] })

      expect { client.find_page(page_path) }.to raise_error(Cms::ContentfulClient::DuplicatePath)
    end

    it "raises GraphQLError when the API reports errors" do
      stub_graphql(errors: [{ "message" => "Cannot query field" }])

      expect { client.find_page(page_path) }.to raise_error(described_class::GraphQLError, /Cannot query field/)
    end
  end

  describe "a subject page" do
    let(:item) do
      {
        "displayText" => "Become an English teacher",
        "path" => subject_path,
        "heading" => nil,
        "description" => "Description",
        "noIndex" => false,
        "introduction" => { "markdown" => "Intro" },
        "whyTeach" => { "markdown" => "Why" },
        "pupilFutures" => { "markdown" => "Futures" },
        "curriculum" => { "markdown" => "Curriculum" },
        "degreeExamples" => { "markdown" => "Degrees" },
        "curriculumSections" => {
          "contentItems" => [
            { "contentItemId" => "abc", "key" => "media-studies", "heading" => "Media", "body" => { "markdown" => "Media body" } },
          ],
        },
        "additionalSections" => { "contentItems" => [] },
      }
    end

    it "maps the item and its picked sections onto Cms::SubjectPage" do
      stub_graphql(data: { "subjectPage" => [item] })

      page = client.find_page(subject_path)

      expect(page).to be_a(Cms::SubjectPage)
      expect(page).to have_attributes(body: "Curriculum", introduction: "Intro", additional_sections: [])
      expect(page.curriculum_sections.map { |section| [section.key, section.heading, section.body] })
        .to eq([["media-studies", "Media", "Media body"]])
    end

    it "treats empty optional fields as blank rather than failing" do
      stub_graphql(data: { "subjectPage" => [item.merge("pupilFutures" => nil, "additionalSections" => nil)] })

      expect(client.find_page(subject_path).pupil_futures).to eq("")
    end
  end
end

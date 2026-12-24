require "faraday"
require "faraday_middleware"

module Cms
  # Reads published content from OrchardCore's headless GraphQL API and
  # normalises it into the Contentful-shaped hashes the Cms models expect.
  class OrchardCoreClient
    PageNotFound = Cms::ContentfulClient::PageNotFound
    DuplicatePath = Cms::ContentfulClient::DuplicatePath
    class GraphQLError < StandardError; end

    SECTION_FIELDS = "contentItemId key heading body { markdown }".freeze

    PAGE_QUERY = <<~GRAPHQL.freeze
      query($path: String!) {
        contentPage(first: 2, where: { path: $path }) {
          displayText path heading description noindex body { markdown }
        }
      }
    GRAPHQL

    SUBJECT_QUERY = <<~GRAPHQL.freeze
      query($path: String!) {
        subjectPage(first: 2, where: { path: $path }) {
          displayText path heading description noIndex
          introduction { markdown }
          whyTeach { markdown }
          pupilFutures { markdown }
          curriculum { markdown }
          degreeExamples { markdown }
          curriculumSections { contentItems { ... on SubjectSection { #{SECTION_FIELDS} } } }
          additionalSections { contentItems { ... on SubjectSection { #{SECTION_FIELDS} } } }
        }
      }
    GRAPHQL

    def initialize(base_url: ENV.fetch("ORCHARD_URL"))
      @endpoint = "#{base_url.chomp('/')}/api/graphql"

      @connection = Faraday.new do |connection|
        connection.headers["Accept"] = "application/json"

        connection.options.open_timeout = 2
        connection.options.timeout = 5

        connection.request :json
        connection.response :json
        connection.response :raise_error
        connection.adapter Faraday.default_adapter
      end
    end

    def find_page(path)
      subject_page = Cms::Routing.subject_page?(path)
      key = subject_page ? "subjectPage" : "contentPage"
      items = query(subject_page ? SUBJECT_QUERY : PAGE_QUERY, path: path).fetch(key)

      raise PageNotFound, "No published OrchardCore page for #{path}" if items.empty?
      raise DuplicatePath, "Multiple OrchardCore pages for #{path}" if items.length > 1

      subject_page ? build_subject_page(items.first) : Cms::Page.new(entry(page_fields(items.first, "noindex")))
    end

  private

    def query(document, variables)
      body = @connection.post(@endpoint, { query: document, variables: variables }).body
      raise GraphQLError, body["errors"].pluck("message").join("; ") if body["errors"].present?

      body.fetch("data")
    end

    def build_subject_page(item)
      sections = %w[curriculumSections additionalSections].index_with do |name|
        item.dig(name, "contentItems").to_a.compact
      end

      fields = page_fields(item, "noIndex").merge(
        "introduction" => markdown(item["introduction"]),
        "whyTeach" => markdown(item["whyTeach"]),
        "pupilFutures" => markdown(item["pupilFutures"]),
        "curriculum" => markdown(item["curriculum"]),
        "degreeExamples" => markdown(item["degreeExamples"]),
        "curriculumSections" => links(sections["curriculumSections"]),
        "additionalSections" => links(sections["additionalSections"]),
      )

      Cms::SubjectPage.new(entry(fields), includes: { "Entry" => sections.values.flatten.map { |section| section_entry(section) } })
    end

    def page_fields(item, noindex_field)
      {
        "path" => item.fetch("path"),
        "title" => item.fetch("displayText"),
        "heading" => item["heading"],
        "description" => item["description"],
        "noindex" => item[noindex_field] || false,
        "body" => markdown(item["body"]),
      }
    end

    def entry(fields)
      { "fields" => fields }
    end

    def section_entry(section)
      {
        "sys" => { "id" => section.fetch("contentItemId"), "contentType" => { "sys" => { "id" => "subjectSection" } } },
        "fields" => {
          "key" => section.fetch("key"),
          "heading" => section.fetch("heading"),
          "body" => markdown(section["body"]),
        },
      }
    end

    def links(sections)
      sections.map { |section| { "sys" => { "id" => section.fetch("contentItemId") } } }
    end

    def markdown(field)
      field&.fetch("markdown", nil).to_s
    end
  end
end

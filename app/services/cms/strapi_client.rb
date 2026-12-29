require "faraday"
require "faraday_middleware"

module Cms
  # Reads content from Strapi's REST API and normalises it into the
  # Contentful-shaped hashes the Cms models expect. Drafts (preview) need an
  # API token; published content is public.
  class StrapiClient
    PageNotFound = Cms::ContentfulClient::PageNotFound
    DuplicatePath = Cms::ContentfulClient::DuplicatePath

    def initialize(base_url: ENV.fetch("STRAPI_URL"), token: nil, preview: false)
      @preview = preview
      token ||= ENV.fetch("STRAPI_API_TOKEN") if preview

      @connection = Faraday.new(url: base_url.chomp("/")) do |connection|
        connection.headers["Accept"] = "application/json"
        connection.headers["Authorization"] = "Bearer #{token}" if preview

        connection.options.open_timeout = 2
        connection.options.timeout = 5

        connection.response :json
        connection.response :raise_error
        connection.adapter Faraday.default_adapter
      end
    end

    def find_page(path)
      subject_page = Cms::Routing.subject_page?(path)
      response = @connection.get(subject_page ? "/api/subject-pages" : "/api/content-pages", params(path, subject_page))
      items = response.body.fetch("data")

      raise PageNotFound, "No #{@preview ? 'draft' : 'published'} Strapi page for #{path}" if items.empty?
      raise DuplicatePath, "Multiple Strapi pages for #{path}" if items.length > 1

      subject_page ? build_subject_page(items.first) : Cms::Page.new(entry(page_fields(items.first)))
    end

  private

    def params(path, subject_page)
      query = { "filters" => { "path" => { "$eq" => path } }, "pagination" => { "limit" => 2 } }
      query["status"] = "draft" if @preview
      query["populate"] = { "curriculumSections" => "true", "additionalSections" => "true" } if subject_page
      query
    end

    def build_subject_page(item)
      sections = %w[curriculumSections additionalSections].index_with { |name| item.fetch(name, nil).to_a }

      fields = page_fields(item).merge(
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

    def page_fields(item)
      {
        "path" => item.fetch("path"),
        "title" => item.fetch("title"),
        "heading" => item["heading"],
        "description" => item["description"],
        "noindex" => item["noindex"] || false,
        "body" => markdown(item["body"]),
      }
    end

    def entry(fields)
      { "fields" => fields }
    end

    def section_entry(section)
      {
        "sys" => { "id" => section.fetch("documentId"), "contentType" => { "sys" => { "id" => "subjectSection" } } },
        "fields" => {
          "key" => section.fetch("key"),
          "heading" => section.fetch("heading"),
          "body" => markdown(section["body"]),
        },
      }
    end

    def links(sections)
      sections.map { |section| { "sys" => { "id" => section.fetch("documentId") } } }
    end

    def markdown(value)
      value.to_s
    end
  end
end

require "faraday"
require "faraday_middleware"

module Cms
  class ContentfulClient
    class PageNotFound < StandardError; end
    class DuplicatePath < StandardError; end

    def initialize(
      space: ENV.fetch("CONTENTFUL_SPACE_ID"),
      environment: ENV.fetch("CONTENTFUL_ENVIRONMENT", "master"),
      token: nil,
      preview: false
    )
      token ||= ENV.fetch(preview ? "CONTENTFUL_PREVIEW_TOKEN" : "CONTENTFUL_DELIVERY_TOKEN")
      @entries_path = "/spaces/#{space}/environments/#{environment}/entries"

      host = preview ? "https://preview.contentful.com" : "https://cdn.contentful.com"
      @connection = Faraday.new(url: host) do |connection|
        connection.headers["Authorization"] = "Bearer #{token}"
        connection.headers["Accept"] = "application/json"

        connection.options.open_timeout = 2
        connection.options.timeout = 5

        connection.response :json
        connection.response :raise_error
        connection.adapter Faraday.default_adapter
      end
    end

    def find_page(path)
      subject_page = Cms::Routing.subject_page?(path)
      response = @connection.get(
        @entries_path,
        {
          "content_type" => subject_page ? "subjectPage" : "contentPage",
          "fields.path" => path,
          "include" => subject_page ? 1 : 0,
          "limit" => 2,
        },
      )

      entries = response.body.fetch("items")

      raise PageNotFound, "No published Contentful page for #{path}" if entries.empty?
      raise DuplicatePath, "Multiple Contentful pages for #{path}" if entries.length > 1

      if subject_page
        Cms::SubjectPage.new(entries.first, includes: response.body.fetch("includes", {}))
      else
        Cms::Page.new(entries.first)
      end
    end
  end
end

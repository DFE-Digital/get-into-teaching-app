module Cms
  class Routing
    PREVIEW_PREFIX = "/internal/contentful/preview".freeze

    PATHS = %w[
      /life-as-a-teacher/pay-and-benefits/teachers-pension-scheme
    ].freeze

    def self.enabled_for?(path)
      ENV["CONTENTFUL_ENABLED"] == "true" && PATHS.include?(path)
    end

    def self.preview_path?(path)
      path == PREVIEW_PREFIX || path.start_with?("#{PREVIEW_PREFIX}/")
    end
  end
end

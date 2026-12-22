module Cms
  class Routing
    PREVIEW_PREFIX = "/internal/contentful/preview".freeze

    PATHS = %w[
      /life-as-a-teacher/pay-and-benefits/teachers-pension-scheme
    ].freeze
    SUBJECT_PATHS = %w[
      /life-as-a-teacher/explore-subjects/physics
      /life-as-a-teacher/explore-subjects/english
    ].freeze

    def self.enabled_for?(path)
      return false unless ENV["CONTENTFUL_ENABLED"] == "true"

      PATHS.include?(path) || (ENV["CONTENTFUL_SUBJECTS_ENABLED"] == "true" && subject_page?(path))
    end

    def self.subject_page?(path)
      SUBJECT_PATHS.include?(path)
    end

    def self.preview_path?(path)
      path == PREVIEW_PREFIX || path.start_with?("#{PREVIEW_PREFIX}/")
    end
  end
end

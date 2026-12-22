module Cms
  class Routing
    PATHS = %w[
      /life-as-a-teacher/pay-and-benefits/teachers-pension-scheme
    ].freeze

    def self.enabled_for?(path)
      ENV["CONTENTFUL_ENABLED"] == "true" && PATHS.include?(path)
    end
  end
end

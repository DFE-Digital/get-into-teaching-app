module Cms
  class Provider
    class PreviewUnsupported < StandardError; end

    def self.name
      ENV.fetch("CMS_PROVIDER", "contentful")
    end

    def self.preview_supported?
      name == "contentful"
    end

    def self.client(preview: false)
      case name
      when "contentful" then Cms::ContentfulClient.new(preview: preview)
      when "orchard_core"
        raise PreviewUnsupported, "OrchardCore preview is not supported yet" if preview

        Cms::OrchardCoreClient.new
      else
        raise ArgumentError, "Unknown CMS_PROVIDER #{name.inspect}"
      end
    end
  end
end

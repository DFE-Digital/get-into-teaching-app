module Cms
  class Page
    attr_reader :path, :body, :frontmatter

    def initialize(entry, body_field = "body")
      fields = entry.fetch("fields")

      @path = fields.fetch("path")
      @body = fields.fetch(body_field)
      @frontmatter = {
        "title" => fields.fetch("title"),
        "heading" => fields["heading"].presence || fields.fetch("title"),
        "description" => fields.fetch("description"),
        "noindex" => fields.fetch("noindex", false),
      }
    end
  end
end

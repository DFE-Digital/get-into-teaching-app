module Cms
  class SubjectSection
    attr_reader :key, :heading, :body

    def initialize(entry)
      fields = entry.fetch("fields")
      @key = fields.fetch("key")
      @heading = fields.fetch("heading")
      @body = fields.fetch("body")
    end
  end
end

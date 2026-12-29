module Cms
  class SubjectPage < Page
    class UnresolvedSection < StandardError; end

    QUOTES = {
      "physics" => %w[quote_science_jane quote_progression_chris],
      "english" => %w[quote_progression_chris quote_english_laura],
    }.freeze

    attr_reader :introduction, :why_teach, :pupil_futures, :degree_examples,
                :curriculum_sections, :additional_sections

    def initialize(entry, includes: {})
      super(entry, "curriculum")
      fields = entry.fetch("fields")
      @introduction = fields.fetch("introduction")
      @why_teach = fields.fetch("whyTeach")
      @pupil_futures = fields.fetch("pupilFutures")
      @degree_examples = fields.fetch("degreeExamples")
      included_entries = includes.fetch("Entry", []).index_by { |included| included.fetch("sys").fetch("id") }
      @curriculum_sections = resolve_sections(fields.fetch("curriculumSections", []), included_entries)
      @additional_sections = resolve_sections(fields.fetch("additionalSections", []), included_entries)
    end

    def quote_partials
      QUOTES.fetch(path.split("/").last).map { |quote| "content/shared/quotes/#{quote}" }
    end

  private

    def resolve_sections(links, included_entries)
      links.map do |link|
        id = link.fetch("sys").fetch("id")
        entry = included_entries.fetch(id) do
          raise UnresolvedSection, "Cannot resolve Contentful subject section #{id} for #{path}"
        end
        unless entry.dig("sys", "contentType", "sys", "id") == "subjectSection"
          raise UnresolvedSection, "Expected subjectSection entry #{id} for #{path}"
        end

        SubjectSection.new(entry)
      end
    end
  end
end

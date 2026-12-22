module ContentHelper
  include Values

  def article_classes(front_matter)
    ["markdown", front_matter["article_classes"]].flatten.compact.tap do |classes|
      classes << "fullwidth" if front_matter["fullwidth"]
    end
  end

  def display_content_errors?
    Rails.application.config.x.display_content_errors
  end

  def cms_markdown(content)
    sanitize Kramdown::Document.new(content, toc_levels: 1..2).to_html
  end
end

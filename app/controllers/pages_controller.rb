class PagesController < ApplicationController
  class InvalidTemplateName < RuntimeError; end
  class InvalidPrivacyPolicy < RuntimeError; end

  before_action :init_funding_widget, only: %i[bursaries]
  prepend_before_action :disable_preview_caching, only: :contentful_preview
  before_action :authorize_contentful_preview, only: :contentful_preview

  MISSING_TEMPLATE_EXCEPTIONS = [
    ActionView::MissingTemplate,
    InvalidTemplateName,
  ].freeze

  PAGE_TEMPLATE_FILTER = %r{\A[a-zA-Z0-9][a-zA-Z0-9_\-/]*(\.[a-zA-Z]+)?\z}
  PRIVACY_POLICY_ID_FILTER = %r{^[0-9a-fA-F]{8}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{4}\b-[0-9a-fA-F]{12}$}

  caches_page :cookies
  # Pages that use a runtime component (see RUNTIME_COMPONENT_TYPES) must render
  # on every request, so they cannot be page-cached (a cached static file would
  # freeze the component and ignore the ?now=/?branch= overrides).
  caches_page :show, unless: :page_uses_runtime_component?

  rescue_from *MISSING_TEMPLATE_EXCEPTIONS, with: :rescue_missing_template
  rescue_from InvalidPrivacyPolicy, with: :rescue_invalid_privacy_policy
  rescue_from Cms::ContentfulClient::PageNotFound, with: :rescue_missing_contentful_page

  PAGE_LAYOUTS = [
    "layouts/home",
    "layouts/accordion",
    "layouts/steps",
    "layouts/minimal",
    "layouts/stories/landing",
    "layouts/stories/list",
    "layouts/stories/story",
    "layouts/welcome",
    "layouts/category",
  ].freeze

  def privacy_policy
    @page_title = "Privacy Policy"
    policy_id = params[:id]

    raise InvalidPrivacyPolicy if policy_id && policy_id !~ PRIVACY_POLICY_ID_FILTER

    @privacy_policy = if policy_id
                        GetIntoTeachingApiClient::PrivacyPoliciesApi.new.get_privacy_policy(policy_id)
                      else
                        GetIntoTeachingApiClient::PrivacyPoliciesApi.new.get_latest_privacy_policy
                      end

    breadcrumb @page_title, request.path
  end

  def cookies
    breadcrumb "Cookies Policy", request.path

    render layout: "disclaimer"
  end

  def show
    render_page(params[:page])
  end

  def contentful_preview
    raise_not_found unless Cms::Routing.enabled_for?(content_template(params[:page]))

    @contentful_preview = true
    noindex
    render_page(params[:page])
  end

  # Avoid caching by rendering these pages manually:
  def home
    render_page("home")
  end

  def campus_mailing_list
    render_page("landing/campus-mailing-list")
  end

  def get_the_most_from_events
    render_page("events/get-the-most-from-events")
  end

  def what_happens_at_events_transcript
    render_page("events/what-happens-at-events-transcript")
  end

  def bursaries
    render_page("funding-and-support/bursaries")
  end

  def authenticate?
    # Preview and /values require authentication even on the public site.
    %w[values contentful_preview].include?(action_name) || super
  end

  def values
    # restrict the /values page to any user who has a login
    render_forbidden if session[:user].blank?
    render template: "pages/values", layout: "content"
  end

private

  def disable_preview_caching
    response.headers["Cache-Control"] = "private, no-store"
    response.headers["X-Robots-Tag"] = "noindex, nofollow"
  end

  def authorize_contentful_preview
    user = session[:user]
    render_forbidden unless user.publisher? || user.author?
  end

  def adviser_sign_up_url
    teacher_training_adviser_step_path(:identity)
  end

  def init_funding_widget
    if params[:funding_widget].present?
      @funding_widget = FundingWidget.new(funding_widget_params)
      @funding_widget.valid?
      @funding_widget.content_errors.each { |e| add_content_error(e) }
      @content_errors_title = "There is a problem" unless @funding_widget.valid?
    else
      @funding_widget = FundingWidget.new
    end
  end

  def render_page(path)
    @page = ::Pages::Page.find content_template(path)

    if Cms::Routing.enabled_for?(@page.path)
      client = @contentful_preview ? Cms::ContentfulClient.new(preview: true) : Cms::ContentfulClient.new
      @contentful_page = client.find_page(@page.path)
    end

    @page.ancestors.reverse.each do |page|
      title = page.heading || page.title
      breadcrumb title, page.path if title.present?
    end

    if @contentful_page
      @front_matter = TemplateHandlers::Markdown.global_front_matter
        .deep_merge(@page.frontmatter.to_h.deep_stringify_keys)
        .merge(@contentful_page.frontmatter)
      if @contentful_page.is_a?(Cms::SubjectPage)
        @front_matter["content"] = @front_matter.fetch("content").map do |partial|
          partial == "content#{@page.path}/article" ? "content/shared/subject-pages/article" : partial
        end
      end
      breadcrumb @front_matter["heading"] || @front_matter["title"], @page.path
      response.headers["Cache-Control"] = "no-store" unless @contentful_preview
      render template: "pages/contentful", layout: page_layout
    else
      title = @page.heading || @page.title
      breadcrumb title, @page.path if title.present?
      render template: @page.template, layout: page_layout
    end
  end

  def funding_widget_params
    params.require(:funding_widget).permit(:subject)
  end

  def page_uses_runtime_component?
    return true if @contentful_page

    return false unless @page

    return true if @page.frontmatter.respond_to?(:nocache) && @page.frontmatter.nocache

    @page.frontmatter.to_h.keys.map(&:to_s).intersect?(
      TemplateHandlers::Markdown::RUNTIME_COMPONENT_TYPES,
    )
  end

  def page_layout
    layout = @page.frontmatter[:layout]
    return layout if PAGE_LAYOUTS.include?(layout)

    "layouts/content"
  end

  def content_template(path)
    "/#{filtered_page_template(path)}"
  end

  def filtered_page_template(path)
    path.to_s.tap do |page|
      raise InvalidTemplateName if page !~ PAGE_TEMPLATE_FILTER
    end
  end

  def rescue_missing_template
    respond_to do |format|
      format.html do
        render \
          template: "errors/not_found",
          layout: "application",
          status: :not_found
      end

      format.all do
        render status: :not_found, body: nil
      end
    end
  end

  def rescue_missing_contentful_page(error)
    Rails.logger.warn(error.message)
    response.headers["Cache-Control"] = "no-store" unless @contentful_preview
    rescue_missing_template
  end

  def rescue_invalid_privacy_policy
    respond_to do |format|
      format.html do
        render \
          template: "errors/bad_request",
          layout: "application",
          status: :bad_request
      end

      format.all do
        render status: :bad_request, body: nil
      end
    end
  end
end

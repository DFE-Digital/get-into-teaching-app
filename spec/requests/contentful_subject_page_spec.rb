require "rails_helper"

describe "Contentful subject pages", type: :request do
  let(:path) { "/life-as-a-teacher/explore-subjects/physics" }
  let(:payload) { JSON.parse(File.read(Rails.root.join("spec/fixtures/files/contentful/physics.json"))) }
  let(:entry) { payload.fetch("items").first }
  let(:included_entries) { payload.fetch("includes") }
  let(:page) { Cms::SubjectPage.new(entry, includes: included_entries) }
  let(:client) { instance_double(Cms::ContentfulClient) }
  let(:document) { Nokogiri::HTML(response.body) }

  before do
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("CONTENTFUL_ENABLED").and_return("true")
    allow(ENV).to receive(:[]).with("CONTENTFUL_SUBJECTS_ENABLED").and_return("true")
    allow(Cms::ContentfulClient).to receive(:new).and_return(client)
    allow(client).to receive(:find_page).with(path) { page }
  end

  it "renders CMS sections in the existing subject layout without duplicating the curriculum" do
    entry["fields"]["title"] = "CMS physics title"
    get path

    expect(response).to have_http_status(:ok)
    expect(document.at("h1").text.strip).to eq("CMS physics title")
    expect(document.at(".landing-hero").text).to include(entry["fields"]["introduction"])
    expect(document.css(".row.inset").text).to include(
      "artificial intelligence", "astronomy and sound engineering",
      "business studies and finance", "a teacher training course"
    )
    expect(document.css('a[href="https://www.thenational.academy/teachers/programmes/science-secondary-ks3/units"]').length).to eq(1)
    expect(response.body).to include("Jane, physics and robotics teacher", "Chris Farr, teacher training adviser")
    expect(response.body).to include("hero-images/physics", "teacher-training-adviser")
    expect(response.headers["Cache-Control"]).to eq("no-store")
  end

  it "uses updated CMS prose instead of local paragraphs and sanitises section Markdown" do
    entry["fields"]["introduction"] = "CMS hero introduction"
    entry["fields"]["whyTeach"] = "**CMS motivation**\n\n<script>alert('unsafe')</script>"
    entry["fields"]["pupilFutures"] = "CMS pupils' futures"
    entry["fields"]["curriculum"] = "CMS curriculum"
    entry["fields"]["degreeExamples"] = "CMS degrees"
    included_entries.fetch("Entry").first["fields"]["body"] = "CMS engineers"
    get path

    expect(document.at(".landing-hero").text).to include("CMS hero introduction")
    expect(document.at(".row.inset strong").text).to eq("CMS motivation")
    expect(document.css(".row.inset script")).to be_empty
    expect(document.css(".row.inset").text).to include("CMS pupils", "CMS curriculum", "CMS degrees", "CMS engineers")
    expect(response.body).not_to include("artificial intelligence", "astronomy and sound engineering", "business studies and finance")
  end

  context "with date-dependent funding" do
    it "retains the 2025 hero and funding section values" do
      get path, params: { branch: "2025" }

      funding = "Tax-free bursaries of #{Value.get('bursaries_postgraduate_physics')} or scholarships of #{Value.get('scholarships_physics')}"
      expect(document.at(".landing-hero").text).to include(entry["fields"]["introduction"], funding)
      expect(document.css(".row.inset").text).to include(funding)
      expect(response.body).not_to match(/\$[a-zA-Z0-9_]+\$/)
    end

    it "retains the 2026 hero and funding section values without scholarships" do
      get path, params: { branch: "2026" }

      funding = "Tax-free bursaries of up to #{Value.get('bursaries_2026_postgraduate_physics_relevant')}"
      expect(document.at(".landing-hero").text).to include(entry["fields"]["introduction"], funding)
      expect(document.css(".row.inset").text).to include(funding)
      expect(document.at(".landing-hero").text).not_to include("scholarships")
    end

    it "retains the default funding guidance without advertising a dated hero amount" do
      get path, params: { branch: "default" }

      expect(document.at(".landing-hero").text).to include(entry["fields"]["introduction"])
      expect(document.at(".landing-hero").text).not_to include("Tax-free bursaries")
      expect(document.css(".row.inset").text).to include("2027 to 2028 academic year")
    end
  end

  it "preserves the local physics page when subject migration is disabled" do
    allow(ENV).to receive(:[]).with("CONTENTFUL_SUBJECTS_ENABLED").and_return("false")
    get path, params: { branch: "2026" }

    expect(response).to have_http_status(:ok)
    expect(document.at(".landing-hero").text).to include(
      entry["fields"]["introduction"],
      "Tax-free bursaries of up to #{Value.get('bursaries_2026_postgraduate_physics_relevant')}",
    )
    expect(response.body).to include("artificial intelligence", "business studies and finance")
    expect(Cms::ContentfulClient).not_to have_received(:new)
  end

  it "preserves the local page when the main Contentful flag is disabled" do
    allow(ENV).to receive(:[]).with("CONTENTFUL_ENABLED").and_return("false")
    get path

    expect(response).to have_http_status(:ok)
    expect(Cms::ContentfulClient).not_to have_received(:new)
  end

  it "does not migrate other subject pages" do
    get "/life-as-a-teacher/explore-subjects/biology"

    expect(response).to have_http_status(:ok)
    expect(document.at("h1").text).to include("biology")
    expect(Cms::ContentfulClient).not_to have_received(:new)
  end

  it "previews unpublished subject content with a visible notice and no indexing" do
    entry["fields"]["introduction"] = "Unpublished physics introduction"
    allow_basic_auth_users([{ username: "editor", password: "test-password", role: "author" }])
    get internal_contentful_preview_path(page: path.delete_prefix("/")),
        headers: basic_auth_headers("editor", "test-password")

    expect(response).to have_http_status(:ok)
    expect(document.at(".landing-hero").text).to include("Unpublished physics introduction")
    expect(response.body.scan("Contentful draft preview").length).to eq(1)
    expect(response.body.index("Contentful draft preview")).to be < response.body.index('class="landing-hero')
    expect(response).not_to be_indexed
    expect(response.headers["Cache-Control"]).to eq("private, no-store")
    expect(Cms::ContentfulClient).to have_received(:new).with(preview: true)
  end

  it "renders physics optional sections with their engineering CTA" do
    section = included_entries.fetch("Entry").first.fetch("fields")
    section["heading"] = "CMS engineering route"
    section["body"] = "CMS engineering advice"
    get path

    expect(response).to have_http_status(:ok)
    expect(document.css(".row.inset").text).to include("CMS engineering route", "CMS engineering advice")
    expect(document.at('.row.inset a[href="/life-as-a-teacher/explore-subjects/engineers-teach-physics"]')).to be_present
    expect(response.body.index("CMS engineering route")).to be > response.body.index("Fund your teacher training")
    expect(response.body).not_to include("there’s a teacher training course designed")
  end

  it "omits the engineering section when no additional sections are referenced" do
    entry["fields"].delete("additionalSections")
    get path

    expect(response).to have_http_status(:ok)
    expect(document.css(".row.inset").text).not_to include("Engineers teach physics")
    expect(document.at('.row.inset a[href="/life-as-a-teacher/explore-subjects/engineers-teach-physics"]')).to be_nil
  end

  context "with English" do
    let(:path) { "/life-as-a-teacher/explore-subjects/english" }
    let(:payload) { JSON.parse(File.read(Rails.root.join("spec/fixtures/files/contentful/english.json"))) }
    let(:entry) { payload.fetch("items").first }
    let(:included_entries) { payload.fetch("includes") }

    it "uses the shared renderer with English content, quotes and optional media studies" do
      entry["fields"]["title"] = "CMS English title"
      entry["fields"]["introduction"] = "CMS English introduction"
      entry["fields"]["degreeExamples"] = "CMS English degree guidance"
      get path

      expect(response).to have_http_status(:ok)
      expect(document.at("h1").text.strip).to eq("CMS English title")
      expect(document.at(".landing-hero").text).to include("CMS English introduction")
      expect(document.css(".row.inset").text).to include("CMS English degree guidance", "Teaching media studies")
      expect(document.css('a[href="https://www.thenational.academy/teachers/programmes/english-secondary-ks3/units"]').length).to eq(1)
      expect(response.body).to include("Chris Farr", "Laura")
      expect(response.body).not_to include("Engineers teach physics", "Jane, physics")
      expect(response.body.index("Teaching media studies")).to be < response.body.index("Start your journey into teaching English")
      expect(response.headers["Cache-Control"]).to eq("no-store")
    end

    it "keeps the 2025 media-studies funding guidance in Rails" do
      get path, params: { branch: "2025" }

      expect(document.css(".row.inset").text).to include("no bursary or scholarship for trainee media studies teachers")
    end

    it "keeps the default media-studies funding guidance outside 2025" do
      get path, params: { branch: "2026" }

      expect(document.css(".row.inset").text).to include("no bursary for trainee media studies teachers")
      expect(document.css(".row.inset").text).not_to include("no bursary or scholarship for trainee media studies teachers")
    end

    it "renders optional sections from their linked content rather than local text" do
      section = included_entries.fetch("Entry").first.fetch("fields")
      section["heading"] = "CMS media studies heading"
      section["body"] = "**CMS media advice**"
      get path

      expect(document.css(".row.inset").text).to include("CMS media studies heading", "CMS media advice")
      expect(document.css(".row.inset").text).not_to include("If you have a passion for teaching media")
      expect(document.at('.row.inset a[href="https://www.gov.uk/government/publications/gcse-media-studies"]')).to be_present
    end

    it "does not require physics-only fields or optional sections" do
      entry["fields"].delete("curriculumSections")
      get path

      expect(response).to have_http_status(:ok)
      expect(response.body).not_to include("Teaching media studies", "Engineers teach physics")
      expect(document.css(".row.inset").text).to include("Fund your teacher training")
    end

    it "preserves the local English page when subject migration is disabled" do
      allow(ENV).to receive(:[]).with("CONTENTFUL_SUBJECTS_ENABLED").and_return("false")
      get path

      expect(response).to have_http_status(:ok)
      expect(response.body).to include("Teaching media studies", "English teacher training courses")
      expect(Cms::ContentfulClient).not_to have_received(:new)
    end

    it "previews English drafts using the same authenticated preview route" do
      entry["fields"]["introduction"] = "Unpublished English introduction"
      allow_basic_auth_users([{ username: "editor", password: "test-password", role: "author" }])
      get internal_contentful_preview_path(page: path.delete_prefix("/")),
          headers: basic_auth_headers("editor", "test-password")

      expect(response).to have_http_status(:ok)
      expect(document.at(".landing-hero").text).to include("Unpublished English introduction")
      expect(response).not_to be_indexed
      expect(response.headers["Cache-Control"]).to eq("private, no-store")
      expect(Cms::ContentfulClient).to have_received(:new).with(preview: true)
    end
  end
end

# Configuration

## Environments

The application has 3 extra Rails environments, in addition to the default 3.

1. `development` - used for local development
1. `test` - used for running the test suites in an isolated manner
1. `production` - the 'live' production copy of the application
1. `rolling` - 'production-like' - continuously delivered, reflects current master
1. `preprod` - 'production-like' - stage before release to final production
1. `pagespeed` - 'production-like' - pipes page speed metrics to Prometheus on boot

**NOTE:** It is **important** if checking for the production environment to also
check for other 'production-like' environments unless you really intend to only
check for production, ie.

```ruby
if Rails.env.rolling? || Rails.env.preprod? || Rails.production?
```

## Public Configuration

First its worth mentioning that all config from `production.rb` is inherited by
both `rolling.rb`, `preprod.rb` and `pagespeed.rb` so separate configuration may not be required.

Publicly visible Environment Variables can be added to the relevant `.env`
files for each environment

1. `/.env.production`
1. `/.env.rolling`
1. `/.env.preprod`

## Private Configuration - ie secrets

All secrets are stored in Azure keyvaults. You can use the Makefile to view/edit secrets:

```
az login
make test edit-app-secrets
make test print-app-secrets
```

To setup the local environment with secrets you need to run:

```
az login
make local setup-local-env
```

This will populate `.env.development` with local development secrets. It also combines any non-secret environment variables from `.env.development.yml`.

## Contentful spike

Selected pages can use published Contentful content instead of their local
Markdown body. This is disabled by default. To enable it locally, add the
following to the ignored `.env.development` file and restart Rails:

```dotenv
CONTENTFUL_ENABLED=true
CONTENTFUL_SPACE_ID=your-space-id
CONTENTFUL_ENVIRONMENT=master
CONTENTFUL_DELIVERY_TOKEN=your-delivery-token
```

The standard-page allowlist in `app/models/cms/routing.rb` contains
`/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme`. The entry must use
the `contentPage` content type and have a matching `path` field. Subject pages
use the same `CONTENTFUL_ENABLED` flag, with their model described below.

Rails retains the local page's layout, ancestor breadcrumbs and shared promos.
Contentful supplies its title, heading, description, noindex flag and Markdown
body. The body is sanitised and does not process component or value placeholders.
Keep the local Markdown file: navigation and sitemap discovery still use it.
Changes to navigation or sitemap metadata remain developer-managed in this spike.

Selected pages bypass the static page cache and return `Cache-Control: no-store`.
Each request fetches published content; Contentful's own delivery cache may
still affect freshness. A missing published entry returns a logged 404, while API
errors propagate to the normal error handling. Neither falls back to Markdown.
Set `CONTENTFUL_ENABLED=false` and restart Rails to deliberately roll back.
For deployment, store the delivery token in Azure Key Vault.

### Subject pages

Physics and English use the same CMS model and shared Rails article template.
Create a second content type with
API ID `subjectPage` and the following field IDs. Use `internalName` as its entry
display field.

| Field ID | Type | Required | Purpose |
| --- | --- | --- | --- |
| `internalName` | Short text | Yes | Editor-facing name |
| `path` | Short text | Yes | Unique full site-relative path |
| `title` | Short text | Yes | Page title and hero heading |
| `heading` | Short text | No | Breadcrumb label, falling back to title |
| `description` | Short text | Yes | SEO description |
| `noindex` | Boolean | No | Defaults to false |
| `introduction` | Long text | Yes | Plain-text hero introduction, excluding funding |
| `whyTeach` | Long text | Yes | Markdown beneath "Why teach [subject]" |
| `pupilFutures` | Long text | Yes | Markdown beneath "Shape your pupils' futures" |
| `curriculum` | Long text | Yes | Markdown beneath "What you'll teach" |
| `degreeExamples` | Long text | Yes | Subject-specific degree guidance |
| `curriculumSections` | References, many | No | Ordered `subjectSection` entries after the curriculum |
| `additionalSections` | References, many | No | Ordered `subjectSection` entries after funding |

Keep fields non-localised for the spike. Use Markdown editors for the section
fields except `introduction`. Fields contain prose, lists and links, not Rails
component placeholders or partial paths. Rails supplies the common section
headings; optional section headings come from Contentful.
Subject pages use the Contentful field ID `curriculum` for their curriculum
Markdown. Standard `contentPage` entries and `subjectSection` entries still use
`body`.

Create a content type with API ID `subjectSection` for optional sections:

| Field ID | Type | Required | Purpose |
| --- | --- | --- | --- |
| `key` | Short text | Yes | Stable section identifier |
| `heading` | Short text | Yes | Section heading; use as the entry display field |
| `body` | Long text | Yes | Section Markdown |

Restrict both reference fields on `subjectPage` to entries of type
`subjectSection`. The two reference fields provide fixed layout positions, not
an arbitrary page builder. References preserve the order chosen by the editor.

Create physics and English entries using their original paths:

```text
/life-as-a-teacher/explore-subjects/physics
/life-as-a-teacher/explore-subjects/english
```

For physics, `spec/fixtures/files/contentful/physics.json` contains the page values
in `items[0].fields` and the engineering section values in
`includes.Entry[0].fields`. Create the section first with key `engineers`, then
reference it from the physics entry's `additionalSections` field. Engineering
content comes only from that linked section; omitting the reference omits the
section.

For English, `spec/fixtures/files/contentful/english.json` contains the page values
in `items[0].fields` and the media-studies section values in
`includes.Entry[0].fields`. Create the section first with key `media-studies`, then
reference it from the English entry's `curriculumSections` field. Contentful
generates its own entry IDs; select your new section rather than copying the
fixture's link ID. These are request-test fixtures, not Contentful CLI import
files.

Rails retains the hero image, layout, quotes, shared teaching and qualification
guidance, calls to action and date-dependent funding. Do not include those shared
sections in the CMS body or they will appear twice. The local Markdown and ERB
files remain available for rollback and page discovery. Rails attaches the
engineering CTA to the physics `engineers` section and the dated media-studies
funding guidance and GCSE link to the English `media-studies` section. Do not copy
these generated footers into section bodies.

Enable Contentful only after all allowlisted entries are ready:

```dotenv
CONTENTFUL_ENABLED=true
```

Restart Rails, then use the draft preview URL:

```text
/internal/contentful/preview/life-as-a-teacher/explore-subjects/physics
/internal/contentful/preview/life-as-a-teacher/explore-subjects/english
```

Publish referenced sections as well as their parent page to make them available
at the original public URLs. Setting `CONTENTFUL_ENABLED=false` and restarting
restores local content for all migrated pages, including physics, English and the
pension page. Other subject pages remain local. Missing required fields,
unresolved references and references to unsupported content types fail explicitly
rather than displaying local text as if it came from Contentful.

### Draft preview

Add `CONTENTFUL_PREVIEW_TOKEN` to the ignored `.env.development` file and restart
Rails. Obtain the Content Preview API token from your Contentful API key; it is
different from the delivery token. Store deployed preview tokens in Azure Key
Vault too.

With `CONTENTFUL_ENABLED=true`, open:

```text
/internal/contentful/preview/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme
```

Preview always requires HTTP Basic authentication, including in local development
and production. Use an existing configured user with the `author` or `publisher`
role. Users without either role cannot preview drafts. Local credentials are
configured through `BASIC_AUTH_CREDENTIALS`, for example
`editor|your-password|author` in `.env.development`; use a unique password and do
not commit it.

Preview uses the same space, environment and path allowlist as published delivery,
but fetches unpublished changes from `preview.contentful.com`. It displays a draft
notice, forces noindex, returns `Cache-Control: private, no-store`, and bypasses
static page caching, including on authentication failures. Public page URLs always
use the Delivery API, even if a visitor adds a `preview` query parameter.

To configure Contentful's entry preview URL, use your Rails application's origin
followed by `/internal/contentful/preview{entry.fields.path}`. This assumes the
`path` field includes its leading slash. The origin must be reachable by the
editor's browser (localhost is suitable for a local spike). Do not put API tokens
or user credentials in preview URLs. Use HTTPS for deployed previews.

## OrchardCore spike

The same pages can be served from OrchardCore instead of Contentful. Rails only
swaps the client: `Cms::OrchardCoreClient` queries OrchardCore's GraphQL API and
normalises the result into the hashes the `Cms` models already expect, so the
models, views, routing allowlists and caching are unchanged. The single
`CONTENTFUL_ENABLED` flag still switches all CMS-managed pages on and off.

```dotenv
CONTENTFUL_ENABLED=true
CMS_PROVIDER=orchard_core
ORCHARD_URL=https://your-host/your-tenant-prefix
```

`CMS_PROVIDER` defaults to `contentful`. `ORCHARD_URL` is the tenant root; the
client appends `/api/graphql`. Only published content is read, anonymously, so
no secret is needed.

### OrchardCore setup

- Enable the GraphQL feature for the tenant, and give the Anonymous role the
  *Execute GraphQL Queries* permission plus View permission on the types below.
- Create three content types and expose them to GraphQL (field names are
  case-sensitive and become GraphQL field names):
  - `ContentPage`: text `path`, `heading`, `description`; boolean `noindex`; Markdown `body`.
  - `SubjectPage`: text `path`, `heading`, `description`; boolean `noIndex`; Markdown
    `introduction`, `whyTeach`, `pupilFutures`, `curriculum`, `degreeExamples`;
    content pickers `curriculumSections` and `additionalSections` (multiple, `SubjectSection` only).
  - `SubjectSection`: text `key`, `heading`; Markdown `body`.
- The title is the item's display text. `path` is a plain text field with a leading
  slash, for example `/life-as-a-teacher/explore-subjects/english`. Rails rejects
  duplicates (`DuplicatePath`) because OrchardCore does not enforce uniqueness.
- Entries must be published. Content that is missing returns a logged 404; API
  errors propagate, as with Contentful. Neither falls back to Markdown.

### Limitations

Draft preview is not available with OrchardCore yet. It would need the
OpenID client-credentials flow enabled on the tenant and a `status: LATEST` query.
Until then `/internal/contentful/preview/...` returns 404 when
`CMS_PROVIDER=orchard_core`.

## Strapi spike

The same three pages can be served from a local Strapi 5 instance. As with
OrchardCore, only the client changes: `Cms::StrapiClient` reads Strapi's REST API
and normalises the response into the hashes the `Cms` models expect. Unlike
OrchardCore, draft preview works.

### Run Strapi locally

The `strapi/` directory holds a development-only project. Its content types are
defined in code (`strapi/src/api/*/content-types`), so there is nothing to model by hand.

```sh
cd strapi
docker compose up -d --build
docker compose logs -f strapi   # wait for "Strapi started successfully"
```

On first start the bootstrap (`strapi/src/index.js`) grants the public role read
access, creates an admin user, seeds the three pages, and logs a read-only API
token as `STRAPI_API_TOKEN=...`. Copy it from the logs once:

```sh
docker compose logs strapi | grep -o 'STRAPI_API_TOKEN=[0-9a-f]*'
```

The admin UI is at <http://localhost:1337/admin> (`admin@example.com` /
`Password123!`, set in `strapi/docker-compose.yml`). All secrets in that file are
throwaway values for local use only. Data lives in the `strapi-data` Docker
volume; `docker compose down -v` resets it, including the token and seed content.

### Point Rails at it

```dotenv
CONTENTFUL_ENABLED=true
CMS_PROVIDER=strapi
STRAPI_URL=http://localhost:1337
STRAPI_API_TOKEN=the-token-from-the-logs
```

`STRAPI_API_TOKEN` is only used for draft preview. Published content is public.
Preview uses the same route and Basic auth as Contentful
(`/internal/contentful/preview{path}`) and asks Strapi for `status=draft`.

### Content model

All three are collection types with draft and publish enabled. Fields match the
Contentful model (`path` is unique and includes its leading slash):

- `content-page`: `path`, `title`, `heading`, `description`, `noindex`, Markdown `body`.
- `subject-page`: the same metadata, Markdown `introduction`, `whyTeach`,
  `pupilFutures`, `curriculum`, `degreeExamples`, and many-to-many relations
  `curriculumSections` and `additionalSections` to `subject-section`.
- `subject-section`: `key`, `heading`, Markdown `body`.

Strapi's `richtext` type stores Markdown, so bodies map straight onto the sanitised renderer.
Relations are only returned when populated, so the client requests them explicitly.

### Draft protection

By default Strapi returns drafts to anyone who can `find` when `?status=draft` is
sent, including anonymous callers. `strapi/src/policies/published-only-without-token.js`
is attached to the content routes and rejects `status=draft` unless the request
carries a valid API token. Keep that policy if this model is ever used beyond the spike.

## HTTP Basic authentication

The app uses HTTP Basic authentication for three purposes:

- To restrict access (site-wide) to any of the production-like environments (except production itself). 

- To restrict access to the `/internal/` path, which is not intended for public use. Access is granted to users with either a `publisher` or `author` role (see `./lib/user.rb`). The `publisher` user type has elevated permissions.

- To restrict access to the `/teacher-training-advisers/feedbacks` portal used for exporting feedback submissions. The `feedback` user type has access to this functionalityl

Users are stored as comma separated list in the following format:

```yaml
username|password|role,username2|password2|role2
```

If a user does not require a role (site-wide authentication), the role credential can be omitted:

```yaml
username|password
```


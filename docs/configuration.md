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

The allowlist in `app/models/cms/routing.rb` initially contains only
`/life-as-a-teacher/pay-and-benefits/teachers-pension-scheme`. The entry must use
the `contentPage` content type and have a matching `path` field.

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

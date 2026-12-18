# To use or update to a ruby version, change BASE_RUBY_IMAGE
ARG BASE_RUBY_IMAGE=ruby:4.0.10-alpine3.23

FROM ${BASE_RUBY_IMAGE} AS base

ENV RAILS_ENV=production \
    NODE_ENV=production \
    RAILS_SERVE_STATIC_FILES=true \
    RAILS_LOG_TO_STDOUT=true \
    RACK_TIMEOUT_SERVICE_TIMEOUT=60 \
    BUNDLE_JOBS=4

RUN mkdir /app
WORKDIR /app

RUN apk update

RUN apk add --no-cache \
  "procps-ng=4.0.5-r0" \
  "libwebp" \
  "busybox>=1.37.0-r34" \
  "busybox-binsh>=1.37.0-r34" \
  "ssl_client>=1.37.0-r34"

RUN apk add --no-cache build-base tzdata shared-mime-info nodejs npm yarn git \
        libffi-dev yaml-dev \
        libc6-compat gcompat \
        postgresql-libs postgresql-dev && rm -rf /var/lib/apt/lists/*

# Install bundler
RUN gem install bundler --version='~> 4.0.20'

# Install NPM packages removing artifacts
COPY package.json yarn.lock .yarnrc.yml ./
# hadolint ignore=DL3060
RUN npm install -g corepack && corepack enable
RUN yarn install --immutable

# Install Gems removing artifacts
COPY .ruby-version Gemfile Gemfile.lock ./
RUN bundle install --jobs=$(nproc --all) && \
    rm -rf /root/.bundle/cache && \
    rm -rf /usr/local/bundle/cache

# Add all remaining files
COPY . .


FROM base AS release-build

RUN apk update
RUN apk add --no-cache \
        pngquant jpegoptim imagemagick parallel \
        && rm -rf /var/lib/apt/lists/*

COPY --from=base /app /app

# See https://github.com/rails/rails/issues/32947 for why we
# bypass the credentials here.
RUN SKIP_YARN_INSTALL=1 SECRET_KEY_BASE=1 RAILS_BUILD=1 bundle exec rake assets:precompile

# Propshaft does not compress, so write .gz/.br siblings for ActionDispatch::Static to serve
RUN node precompress-assets.js public/assets

# Remove node_modules since they are only used to generated the assets and take a lot of space
RUN rm -rf node_modules

# Cap images to have a max width of 1000px
# Lossless optimize PNGs
# Optimize JPEG at 90% quality
RUN find public -type f \( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" \) -exec magick {} -resize 1000\> {} \; \
    && find public -type f -iname "*.png" -exec pngquant --quality=65-80 {} \; \
    && find public -type f \( -iname "*.jpg" -o -iname "*.jpeg" \) -exec jpegoptim -m75 --strip-all {} \;

# Convert to WebP/JPEG-2000 formats (size constraint avoids an error on empty images)
# At 75% quality the images still look good and they are roughly half the size.
# We need to convert after the fingerprinting so the file names are consistent.
SHELL ["/bin/ash", "-eo", "pipefail", "-c"]

RUN find public \( -type f -a \( -iname "*.jpg" -o -iname ".jpeg" -o -iname ".png" \) \) | parallel -eta magick {} -quality 75 "{.}.webp" \
    && find public \( -type f -a \( -iname "*.jpg" -o -iname ".jpeg" \) \) | parallel -eta magick {} -quality 75 "{.}.jp2"


FROM ${BASE_RUBY_IMAGE} AS release

ENV RAILS_ENV=production \
    RAILS_SERVE_STATIC_FILES=true \
    RAILS_LOG_TO_STDOUT=true \
    RACK_TIMEOUT_SERVICE_TIMEOUT=60

# Create app user and group with UID/GID 10001
RUN addgroup -g 10001 -S appgroup && adduser -u 10001 -S appuser -G appgroup

RUN mkdir /app
WORKDIR /app

# Install production image dependencies
RUN apk update

RUN apk add --no-cache tzdata shared-mime-info postgresql-libs postgresql-dev libc6-compat gcompat && \
    rm -rf /var/lib/apt/lists/*

RUN apk add --no-cache \
  "procps-ng=4.0.5-r0" \
  "libwebp" \
  "busybox>=1.37.0-r34" \
  "busybox-binsh>=1.37.0-r34" \
  "ssl_client>=1.37.0-r34"

COPY --from=release-build --chown=appuser:appgroup /app /app
COPY --from=release-build --chown=appuser:appgroup /usr/local/bundle/ /usr/local/bundle/

ARG COMMIT_SHA
ENV SHA=${COMMIT_SHA}
RUN echo "sha-${SHA}" > /etc/get-into-teaching-app-sha

# Switch to non-root user
USER 10001

EXPOSE 3000
ENTRYPOINT ["bundle", "exec"]
CMD ["rails server"]

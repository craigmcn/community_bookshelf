source "https://rubygems.org"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.4"
# The modern asset pipeline for Rails [https://github.com/rails/propshaft]
gem "propshaft"
# Use postgresql as the database for Active Record
gem "pg", "~> 1.7"
# Use the Puma web server [https://github.com/puma/puma]
gem "puma", ">= 5.0"
# Bundle and transpile JavaScript [https://github.com/rails/jsbundling-rails]
gem "jsbundling-rails"
# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"
# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"
# Bundle and process CSS [https://github.com/rails/cssbundling-rails]
gem "cssbundling-rails"
# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"
# CSV — removed from Ruby's default gems since 3.4, used for shelf export/import
gem "csv"

# In-app help pages, built as a mountable engine in engines/handbook
gem "handbook", path: "engines/handbook"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
gem "bcrypt", "~> 3.1.7"

# Authentication
gem "clearance"

# Authorization
gem "pundit"

# HTTP client
gem "faraday"

# Pagination
gem "pagy", "~> 43.8"

# Rate limiting for the JSON API
gem "rack-attack"

# CORS support for the JSON API, so browser-based third-party clients can call it cross-origin
gem "rack-cors"

# Charts (stats & analytics pages)
gem "chartkick"

# Grouping records by time period (for chart trend data)
gem "groupdate"

# Error tracking/APM — no-ops unless SENTRY_DSN is set, see config/initializers/sentry.rb
gem "sentry-ruby"
gem "sentry-rails"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[windows jruby]

# Use the database-backed adapters for Rails.cache and Active Job
gem "solid_cache"
gem "solid_queue"

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Deploy this application anywhere as a Docker container [https://kamal-deploy.org]
gem "kamal", require: false

# Add HTTP asset caching/compression and X-Sendfile acceleration to Puma [https://github.com/basecamp/thruster/]
gem "thruster", require: false

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "debug", platforms: %i[mri windows], require: "debug/prelude"

  # Audits gems for known security defects (use config/bundler-audit.yml to ignore issues)
  gem "bundler-audit", require: false

  # Static analysis for security vulnerabilities [https://brakemanscanner.org/]
  gem "brakeman", require: false

  # StandardRB — opinionated Ruby style (https://github.com/standardrb/standard)
  gem "standard", ">= 1.35.1", require: false
  gem "standard-rails", require: false

  # Flags N+1 queries and unused eager loads; raises in test so CI catches them
  gem "bullet"

  # Generates realistic demo data for db/seeds.rb; CI replants seeds against
  # RAILS_ENV=test (config/ci.rb), so this needs both envs, not just dev.
  gem "faker"
end

group :development do
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  gem "dotenv-rails"
  gem "letter_opener"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  gem "selenium-webdriver"

  # Stubs the Open Library HTTP call when booting the server for Playwright e2e runs
  gem "webmock", require: false

  # Checks /api/v1 responses against doc/openapi.yaml (#271)
  gem "json_schemer", require: false
end

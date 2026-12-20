ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require_relative "support/openapi_contract"

# Runs a change just as the admin role lock is taken, standing in for a concurrent request that
# committed first. minitest/mock (stub) left Minitest in 6.0.
module AdminLockRace
  def while_taking_admin_lock(change)
    original = Role.method(:lock_admin!)
    Role.define_singleton_method(:lock_admin!) do
      change.call
      original.call
    end
    yield
  ensure
    Role.define_singleton_method(:lock_admin!, original)
  end
end

module ActiveSupport
  class TestCase
    include ActiveJob::TestHelper
    include ActionMailer::TestHelper
    include AdminLockRace

    parallelize(workers: :number_of_processors)
    fixtures :all
  end
end

class ActionDispatch::IntegrationTest
  def sign_in_as(user)
    token = SecureRandom.hex(20)
    user.update_columns(remember_token: token)
    cookies[Clearance.configuration.cookie_name] = token
  end

  def auth_headers(user, scopes: ApiToken::SCOPES)
    {"Authorization" => "Bearer #{api_token_for(user, scopes: scopes).plaintext_token}"}
  end

  def api_token_for(user, scopes: ApiToken::SCOPES)
    ApiToken.generate!(user: user, name: "test token", scopes: scopes)
  end
end

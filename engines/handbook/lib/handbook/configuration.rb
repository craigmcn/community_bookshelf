module Handbook
  # The host app's side of the engine: who the user is, which roles they hold and whether
  # they may edit. The engine knows nothing about the host's user model beyond these callables.
  class ConfigurationError < StandardError; end

  class Configuration
    # :auto picks Postgres full-text search on Postgres and LIKE elsewhere (MySQL included,
    # until a host needs a FULLTEXT adapter)
    SEARCH_ADAPTERS = %i[auto postgres like].freeze
    BOT_USER_AGENT = /bot|crawl|spider/i

    attr_reader :current_user, :user_roles, :can_edit, :count_views, :voter_id, :search, :available_roles, :layout

    # Optional: where a signed-out visitor who hits a missing or hidden page is told to sign in
    attr_accessor :sign_in_path

    def initialize
      # No default: the engine's controllers don't inherit the host's, so a guess like
      # controller.current_user would either raise or quietly treat everyone as signed out.
      @current_user = nil
      self.user_roles = ->(_user) { [] }
      self.can_edit = ->(_user) { false }
      self.count_views = ->(user, request) { !editor?(user) && !request.user_agent.to_s.match?(BOT_USER_AGENT) }
      # A signed-in voter's votes follow them across browsers; nil falls back to the visitor cookie
      self.voter_id = ->(user) { user.id }
      self.search = :auto
      self.available_roles = []
      self.layout = "handbook/application"
    end

    %i[current_user user_roles can_edit count_views voter_id].each do |name|
      define_method(:"#{name}=") do |callable|
        raise ArgumentError, "Handbook config.#{name} must respond to #call" unless callable.respond_to?(:call)

        instance_variable_set(:"@#{name}", callable)
      end
    end

    def search=(adapter)
      adapter = adapter.to_sym if adapter.respond_to?(:to_sym)
      unless SEARCH_ADAPTERS.include?(adapter)
        raise ArgumentError, "Handbook config.search must be one of #{SEARCH_ADAPTERS.join(", ")}, not #{adapter}"
      end

      @search = adapter
    end

    # The roles an editor can restrict a section or page to, in the order the form lists them
    def available_roles=(roles)
      @available_roles = Array(roles).map(&:to_s).uniq.freeze
    end

    # The host's layout ("application") renders help inside the app; it then needs the helpers
    # its navbar calls, since the engine's controllers don't inherit the host's (see README).
    def layout=(name)
      raise ArgumentError, "Handbook config.layout must be a layout name" unless name.is_a?(String) && name.present?

      @layout = name
    end

    def user_for(controller)
      raise ConfigurationError, "Set Handbook.config.current_user in an initializer" unless current_user

      current_user.call(controller)
    end

    # Strings, so they compare with the roles arrays stored on sections and pages. A signed-out
    # visitor has none, which matches only public pages.
    def roles_for(user)
      return [] if user.nil?

      Array(user_roles.call(user)).map(&:to_s).uniq
    end

    def editor?(user) = !user.nil? && !!can_edit.call(user)

    def count_view?(user, request) = !!count_views.call(user, request)

    def voter_id_for(user) = user.nil? ? nil : voter_id.call(user)
  end

  class << self
    def config = @config ||= Configuration.new

    def configure
      yield config
      config
    end

    # For tests that swap in their own configuration and put the host's back afterwards
    attr_writer :config
  end
end

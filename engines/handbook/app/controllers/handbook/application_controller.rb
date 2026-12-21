module Handbook
  # Never requires sign-in: help has public pages (signing in, password resets), and a
  # signed-out visitor simply holds no roles. Writes go through require_help_editor!.
  class ApplicationController < ActionController::Base
    layout -> { Handbook.config.layout }

    # Declared here rather than left to the host's defaults, which an API-only host may not set.
    # JSON clients get the same 403 as the host's /api/v1; HTML keeps Rails' own error.
    protect_from_forgery with: :exception
    rescue_from ActionController::InvalidAuthenticityToken, with: :invalid_csrf_token

    helper_method :help_user, :help_roles, :help_editor?, :edit_mode?

    private

    def invalid_csrf_token(error)
      raise error unless request.format.json?

      render json: {error: "Invalid CSRF token"}, status: :forbidden
    end

    def help_user
      return @help_user if defined?(@help_user)

      @help_user = Handbook.config.user_for(self)
    end

    def help_roles = @help_roles ||= Handbook.config.roles_for(help_user)

    def help_editor?
      return @help_editor if defined?(@help_editor)

      @help_editor = Handbook.config.editor?(help_user)
    end

    def require_help_editor!
      head :forbidden unless help_editor?
    end

    # Editors see every page, restricted or not, so they can edit it
    def visible_pages = help_editor? ? Page.all : Page.visible_to(help_roles)

    # The same page views, with edit links, for an editor who turned edit mode on
    def edit_mode? = help_editor? && params[:edit] == "1"
  end
end

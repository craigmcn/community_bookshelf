module Handbook
  # Never requires sign-in: help has public pages (signing in, password resets), and a
  # signed-out visitor simply holds no roles. Writes go through require_help_editor!.
  class ApplicationController < ActionController::Base
    layout -> { Handbook.config.layout }

    # JSON bodies are wrapped by the client, as the API contract says: Rails' wrapping includes
    # only columns, so an unwrapped entry body would be silently dropped
    wrap_parameters false

    # Declared here, since an API-only host may not set it. JSON clients can be a browser app on
    # another allowed origin, which Rails' Origin check refuses, so they're checked on the token
    # alone, as the host's /api/v1 is; HTML forms keep Rails' full check and its 422.
    protect_from_forgery with: :exception, unless: -> { request.format.json? }
    before_action :verify_json_csrf_token!, if: -> { request.format.json? }

    # JSON clients get the host API's error shapes; HTML keeps Rails' own 404 and 400 pages
    rescue_from ActiveRecord::RecordNotFound do |error|
      request.format.json? ? render(json: {error: "Not found"}, status: :not_found) : raise(error)
    end
    rescue_from ActionController::ParameterMissing do |error|
      request.format.json? ? render(json: {error: error.message}, status: :bad_request) : raise(error)
    end

    helper_method :help_user, :help_roles, :help_editor?, :edit_mode?

    private

    def verify_json_csrf_token!
      return if !protect_against_forgery? || request.get? || request.head?
      return if valid_authenticity_token?(session, request.headers["X-CSRF-Token"])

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
      return if help_editor?

      request.format.json? ? render(json: {error: "Only help editors can do that"}, status: :forbidden) : head(:forbidden)
    end

    # Editors see every page, restricted or not, so they can edit it
    def visible_pages = help_editor? ? Page.all : Page.visible_to(help_roles)

    # The same page views, with edit links, for an editor who turned edit mode on
    def edit_mode? = help_editor? && params[:edit] == "1"
  end
end

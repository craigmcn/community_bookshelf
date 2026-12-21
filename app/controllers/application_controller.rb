class ApplicationController < ActionController::Base
  include Clearance::Controller
  include Pundit::Authorization
  include Pagy::Method
  include AuditsModeratorActions
  include SearchQuery

  # help_link_for_current_page, for the navbar's Help menu
  helper Handbook::ContextHelper

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :require_login

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  # Clearance stores any GET. Turbo follows the post-sign-in redirect with fetch and silently
  # drops a non-HTML response such as the CSV export, so the sign-in form seemed to do nothing.
  # Clearing an older stored page too means the visitor always lands on the usual page.
  def store_location
    request.format.html? ? super : clear_return_to
  end

  def user_not_authorized
    flash[:alert] = "You are not authorized to perform this action."
    redirect_back_or_to(root_path)
  end
end

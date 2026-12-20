class ApplicationController < ActionController::Base
  include Clearance::Controller
  include Pundit::Authorization
  include Pagy::Method
  include AuditsModeratorActions
  include SearchQuery

  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  before_action :require_login

  rescue_from Pundit::NotAuthorizedError, with: :user_not_authorized

  private

  # Clearance stores any GET. Turbo follows the post-sign-in redirect with fetch and silently
  # drops a non-HTML response such as the CSV export, so the sign-in form seemed to do nothing.
  def store_location
    super if request.format.html?
  end

  def user_not_authorized
    flash[:alert] = "You are not authorized to perform this action."
    redirect_back_or_to(root_path)
  end
end

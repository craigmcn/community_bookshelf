# Helpers the application layout calls, for help pages rendered in it: Handbook's controllers
# inherit ActionController::Base, so they lack Clearance's helpers and the app's own.
# Not in app/helpers, where helper :all would put this current_user in front of Clearance's.
module HandbookHostLayout
  include NotificationsHelper

  def current_user = help_user

  def signed_in? = !help_user.nil?
end

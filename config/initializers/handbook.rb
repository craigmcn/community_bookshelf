# Help pages list the roles that may see them. Every signed-in user counts as a member
# (User#member? means "neither moderator nor admin", which would hide member pages from staff).
Handbook.configure do |c|
  # From Clearance's rack session, since the engine's controllers don't include Clearance::Controller
  c.current_user = ->(controller) { controller.request.env[:clearance]&.current_user }
  c.user_roles = ->(user) { ["member", *user.roles.where(name: %w[moderator admin]).order(:name).pluck(:name)] }
  c.can_edit = ->(user) { user.admin? }
  c.available_roles = %w[member moderator admin]
  c.search = :postgres
  c.layout = "application"
  c.sign_in_path = "/sign_in"
end

# to_prepare, so the helpers are re-added after a development reload
Rails.application.config.to_prepare do
  Handbook::ApplicationController.helper(HandbookHostLayout)
end

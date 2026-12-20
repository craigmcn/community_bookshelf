# Help pages list the roles that may see them. Every signed-in user counts as a member
# (User#member? means "neither moderator nor admin", which would hide member pages from staff).
Help.configure do |c|
  c.current_user = ->(controller) { controller.current_user }
  c.user_roles = ->(user) { ["member", *user.roles.where(name: %w[moderator admin]).pluck(:name)] }
  c.can_edit = ->(user) { user.admin? }
  c.search = :postgres
end

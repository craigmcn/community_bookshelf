# The dummy app has no users table: tests name the user in a header, and that name is also
# its only role. "admin" edits.
Handbook.configure do |c|
  c.current_user = ->(controller) { controller.request.headers["X-Test-User"].presence }
  c.user_roles = ->(user) { [user] }
  c.can_edit = ->(user) { user == "admin" }
  c.voter_id = ->(user) { %w[member moderator admin].index(user)&.succ }
  c.available_roles = %w[member moderator admin]
  c.search = :postgres
end

# Handbook

A mountable Rails engine for in-app help: sections, pages and entries, filtered by the host
app's roles and mapped to the app pages they explain. See `doc/help-engine/design.md` in
community_bookshelf for the design and `doc/help-engine/plan.md` for the build order.

## Installing

The host app needs Action Text and Active Storage (`bin/rails action_text:install`), since
entry bodies are Action Text rich text. Add the gem, copy its migration with
`bin/rails handbook:install:migrations` and run it, and configure it in an initializer:

```ruby
# Gemfile
gem "handbook", path: "engines/handbook"

# config/initializers/handbook.rb
Handbook.configure do |c|
  # The engine's controllers inherit ActionController::Base, not your ApplicationController,
  # so read the user from your auth library's Rack env (Devise: env["warden"]&.user).
  c.current_user = ->(controller) { controller.request.env[:clearance]&.current_user }
  c.user_roles = ->(user) { user.role_names }   # matched against each page's roles
  c.can_edit = ->(user) { user.admin? }         # gates editing and every write
  c.available_roles = %w[member moderator admin] # the roles the editor's forms offer
  c.search = :postgres                          # :auto, :postgres, :mysql or :like
end
```

`user_roles` and `can_edit` are only called for a signed-in user; a signed-out visitor holds
no roles and sees only public pages. `count_views` (optional) decides whether a page view
counts, and by default skips editors and bots.

## Testing

The engine runs on the host app's bundle (`bin/rails` points `BUNDLE_GEMFILE` at it), and its
dummy app in `test/dummy` loads only Rails and the engine.

```sh
cd engines/handbook
bin/rails db:test:prepare
bin/rails test
```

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
  c.layout = "application"                      # default: the engine's own bare layout
end

# config/routes.rb
mount Handbook::Engine => "/help"
```

`user_roles` and `can_edit` are only called for a signed-in user; a signed-out visitor holds
no roles and sees only public pages. `count_views` (optional) decides whether a page view
counts, and by default skips editors and bots.

## Rendering in your layout

With `c.layout = "application"`, help renders inside your app's layout, which then runs in the
engine's controllers. Two things follow:

- Route helpers in the layout resolve against the engine's routes, so call your app's through
  `main_app.` (`main_app.root_path`). Link to help with `handbook.root_path`.
- The engine's controllers inherit `ActionController::Base`, so give them any helper the layout
  calls, from a `to_prepare` block: `Handbook::ApplicationController.helper(MyLayoutHelpers)`.
  The engine provides `help_user`, `help_roles`, `help_editor?` and `edit_mode?`.

To load Action Text's assets, override the empty partials `handbook/shared/_rich_text_styles`
(pages and the entry form) and `handbook/shared/_rich_text_editor` (the entry form only) in your
`app/views/handbook/shared/`. Both are rendered into `content_for :head`.

## Reading help, and JSON

`/` lists the sections with a page the visitor may read, and `/pages/:id` shows a page with an
`entry-<id>` anchor per entry; a page the visitor can't read is a 404. Both answer JSON (send
`Accept: application/json` for `/`), with entry bodies as rendered HTML. Editors see every page,
and `?edit=1` adds edit links.

## Importing content

Keep help in `db/help/*.yml`, one file per section, and load it with `bin/rails handbook:import`
(`DIR=` for another directory). The file format is documented in `Handbook::Importer`; bodies use
the Markdown subset in `Handbook::Markdown`. Records match by title within their parent: missing
ones are created and nothing is deleted. A record that differs from the file is reported and left
alone, since it may have been edited in the app, unless you pass `OVERWRITE=1`.

## Testing

The engine runs on the host app's bundle (`bin/rails` points `BUNDLE_GEMFILE` at it), and its
dummy app in `test/dummy` loads only Rails and the engine.

```sh
cd engines/handbook
bin/rails db:test:prepare
bin/rails test
```

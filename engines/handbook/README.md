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
  c.search = :postgres                          # :auto (default), :postgres or :like
  c.layout = "application"                      # default: the engine's own bare layout
end

# config/routes.rb
mount Handbook::Engine => "/help"
```

Set `c.sign_in_path` (e.g. `"/sign_in"`) to tell a signed-out visitor who hits a missing or hidden
page that some help needs signing in. `user_roles` and `can_edit` are only called for a signed-in user; a signed-out visitor holds
no roles and sees only public pages. `count_views` (optional) decides whether a page view
counts, and by default skips editors and bots. `voter_id` (optional, default `user.id`) is the
integer a signed-in user's votes are stored under; return nil to have them vote by cookie.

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
and `?edit=1` adds edit links, with the page's views and votes.

## Editing over JSON

The editor answers JSON too, so a host's own front end can edit help. `GET /sections` is the
outline (every section, page, entry and context, plus `available_roles`); sections, pages and
entries take `POST`, `PATCH` and `DELETE` with the body wrapped as `section`, `page` or `entry`
(`title`, `roles`, a page's `section_id`, an entry's rich-text `body`), and `PATCH .../move` with
`{"direction": "up"}`. `GET /entries/:id` gives an entry's editable `body` (what Trix loads)
beside the readers' `body_html`. `POST /pages/:id/contexts` takes `{"context": {"url": ...}}`.
Errors follow the host API's shapes: a 403 `{"error"}` for a non-editor or a bad CSRF token, a 404
`{"error"}`, a 400 `{"error"}` for a missing wrapper, and a 422 `{"errors": [...]}`. Deletes and
moves answer 204. The engine turns off Rails' JSON parameter wrapping, so an unwrapped body is a
400 rather than a save that silently drops an entry's rich-text body. Outline pages carry their
view and vote counts. Images in a body are Active Storage attachments from a direct upload, which
is Rails-specific and not part of the host's API contract.

## Votes and views

Every page ends with "Was this page helpful?". `POST /pages/:id/votes` with `helpful=true` or
`false` records the reader's vote, or changes it: a signed-in user votes as their `voter_id`, a
signed-out one by a token in a signed, permanent `handbook_voter` cookie set by their first vote.
Votes are rate-limited to 20 a minute per IP, through the controller's cache store. The JSON for
`/pages/:id` includes the reader's `vote` (`true`, `false` or `null`). The engine's controllers
declare Rails' forgery protection themselves (an API-only host may not), so a JSON client sends
`X-CSRF-Token` with the page JSON's `csrf_token`, signed in or not; a missing or bad one is a 403
`{"error": "Invalid CSRF token"}`. JSON is checked on the token alone, not the `Origin` header,
so a browser app on another origin (one the host's CORS allows) can vote; HTML forms keep Rails'
full check and its 422.

- A visitor who votes signed out and then signs in can vote again, as themselves.
- Votes aren't tied to the host's users table, so deleting a user leaves their votes counted.
- The page's `helpful_count` and `unhelpful_count` cache its votes; after changing votes outside
  the engine, `bin/rails handbook:recount_votes` rebuilds them.

A view counts once per page per session in 30 minutes, on the page or in the help panel, and
never for prefetches, `HEAD` requests or whatever `count_views` rules out. A host with no session
(an API-only app) can't deduplicate, so there every read counts. The help home lists the five most
viewed pages and the five most helpful, ranked by the Wilson lower bound of their helpful share,
so a page with one vote of one doesn't top pages with many. Both lists only hold pages the visitor
may read (`most_viewed` and `most_helpful` in the home's JSON).

## Searching

`/search?q=` searches the entries on pages the visitor may read, each with its page's and
section's titles, and lists matching pages (up to 20, each with its best 3 entries and a snippet).
The home page has the search box. A query reads `"exact phrase" +must -mustnt other`: a sign
applies to the word or phrase after it, and unsigned terms match when nothing is required and
otherwise only rank. `.json` gives `{"query", "results": [{"id", "title", "section", "path",
"entries": [{"id", "title", "path", "snippet", "snippet_html"}]}]}`, where `snippet_html` is
the escaped snippet with matches in `<mark>`. An empty query, or one that only excludes, finds
nothing.

`c.search` picks the adapter. `:postgres` uses full-text search with English stemming (`club`
finds `clubs`; stop words like `the` are ignored, so a query of only stop words, exclusions
aside, finds nothing) and ranks page titles over entry titles over text. `:like` works on any
database and matches anywhere in a word (`pass` finds `password`), without stemming; on SQLite
it ignores case for ASCII letters only, since SQLite's `lower()` folds nothing else. `:auto`, the default, uses Postgres on Postgres and LIKE
elsewhere. There's no search index: each search builds the text across entries, pages and
sections, which help is small enough to scan, and an index on one table couldn't cover all three.

## Contexts: help for the page being shown

A context ties a help page to an app page. Editors paste the app page's URL into the page's edit
form; the engine recognizes it against your routes and stores the pattern (`/books/:id`) with its
controller and action. A context matches by controller and action, so `/books/:id` never claims
`/books/new`. A pattern no route recognizes (a page served by another app) matches by pattern, the
one with the most literal segments winning. Query strings and fragments are ignored, and a form
re-rendered by a failed `create` or `update` keeps the help of its `new` or `edit` page.

A catch-all route (`get "*path", to: "spa#index"`) recognizes every path, so every context would
store that one action and show on every page. The engine can't skip such a route yet, so a host
with one needs that option added first.

Put the help link in your navbar, and the panel it opens at the end of the body (an offcanvas
inside a `navbar-expand` navbar renders inline), by adding the helper to your controllers:

```ruby
class ApplicationController < ActionController::Base
  helper Handbook::ContextHelper
end
```

```erb
<ul class="navbar-nav"><%= help_link_for_current_page %></ul>
...
<%= help_panel_for_current_page %>
</body>
```

`help_link_for_current_page` renders `handbook/shared/_help_link` with the `pages` the visitor may
read: a link that opens the panel when there are any (its `href` is the first page, for visitors
without JavaScript), or a link to the help home. `help_panel_for_current_page` renders
`handbook/shared/_help_panel`, a Bootstrap offcanvas that lists the pages and loads each one into
a Turbo Frame from `/pages/:id/panel`. Override either partial to change it.

The panel needs Bootstrap's JavaScript, Turbo and the engine's Stimulus controller, registered as
`handbook-panel`. With esbuild, re-export it from your controllers folder:

```js
// app/javascript/controllers/handbook_panel_controller.js
export { default } from "<path to the engine>/app/javascript/handbook/panel_controller"
```

`GET /context?url=/books/1` answers the same question in HTML, or JSON
(`{"pages": [{"id", "title", "path"}]}`).

## Importing content

Keep help in `db/help/*.yml`, one file per section (read in file-name order), and load it with
`bin/rails handbook:import` (`DIR=` for another directory). Run it on every deploy: it only ever
adds what's new.

```yaml
title: Getting started
roles: []                  # optional; empty means everyone
pages:
  - title: Signing in
    roles: [member]        # optional; a page is also limited by its section's roles
    contexts: [/sign_in]   # optional; the app pages this page helps with
    entries:
      - title: How to sign in
        body: |            # the Markdown subset in Handbook::Markdown
          Choose **Sign In**, then enter your email address.
```

Each record's key is its path of parameterized titles (`getting-started/signing-in/how-to-sign-in`),
or a `key:` you give it. Give one before renaming a record in the file, or the new title reads as a
new record; a key repeated in one import is an error. `handbook_imports` remembers every key
imported, with a digest of the record as imported, so:

- a record whose key is new is created (or adopted, if its parent already has an unclaimed one with
  that title);
- a record nobody has edited in the app since the last import takes the file's changes;
- a record edited in the app, renamed included, is reported and left alone, unless `OVERWRITE=1`;
- a record deleted in the app, a context included, stays deleted. To bring one back, delete its `Handbook::Import` row
  and import again.

Nothing in the app is deleted by an import.

## Testing

The engine runs on the host app's bundle (`bin/rails` points `BUNDLE_GEMFILE` at it), and its
dummy app in `test/dummy` loads only Rails and the engine.

```sh
cd engines/handbook
bin/rails db:test:prepare
bin/rails test
```

# Rails help docs engine: schema and layout

Dec 18, 2026 · @Craig

## Verdict

Build it as a private engine for the Bookshelf apps first; publish only if two or three of them use it and you still want to maintain it. No maintained gem covers role-gated sections and pages, rich-text entries with anchors, and URL-pattern contexts together.

- [help\_center](https://www.ruby-toolbox.com/projects/help_center): categories and articles with Trix, no release since December 2021.
- [Dokno](https://libraries.io/rubygems/dokno/1.4.0): mountable knowledge base, author says it is largely unmaintained.
- [Docent](https://github.com/ruralocity/docent): the closest to contexts, but archived and it only linked to external knowledge bases.

The abandoned-gem pattern is the real risk: a public gem means Rails and Ruby version matrices, MySQL and Postgres support, docs and issue triage. A private engine avoids all of that and still saves you rebuilding the system for each app.

## Schema

Seven tables, all prefixed `handbook_`, using only column types that behave the same on MySQL and Postgres. Entry bodies use Action Text from the host app, so they live in the host’s `action_text_rich_texts` table and images go through Active Storage.

| Table | Columns | Indexes and notes |
| --- | --- | --- |
| handbook\_sections | title, position (int), roles (json, not null; the model defaults it to \[\], since MySQL can't default a JSON column), timestamps | index on position |
| handbook\_pages | section\_id (fk), title, position, roles (json, not null, defaulted in the model), views\_count (int, default 0), helpful\_count (int, default 0), unhelpful\_count (int, default 0), timestamps | index on section\_id + position |
| handbook\_entries | page\_id (fk), title, position, search\_text (text), timestamps | index on page\_id + position; body via `has_rich_text :body`; search\_text is plain text taken from the body, refreshed by a callback |
| handbook\_contexts | page\_id (fk), pattern (string), controller\_path (string), action\_name (string), timestamps | unique on page\_id + pattern; index on controller\_path + action\_name; one row per app page and help page pair gives the many-to-many |
| handbook\_votes | page\_id (fk), voter\_id (nullable), voter\_token (nullable string), helpful (boolean), timestamps | unique on page\_id + voter\_id and on page\_id + voter\_token, so a changed vote replaces the old one |
| handbook\_imports | key (string), record\_type, record\_id, timestamps | unique on key; one row per record `handbook:import` created or adopted, kept after the record is deleted so the import doesn't recreate it |
| handbook\_entry\_versions (later) | entry\_id (fk), title, body\_html, editor\_id, created\_at | nice-to-have; no other table depends on it |

Decisions worth remembering:

- **Slugs.** `to_param` returns `"#{id}-#{title.parameterize}"`. `find` casts to the leading integer, so links stay stable when titles change. Entry anchors are id-only (`entry-12`): a browser matches a `#fragment` exactly, so a title in it would break links on rename.
- **Roles.** An empty array means public. JSON is portable across both databases, but containment queries are not (`JSON_CONTAINS` on MySQL, `@>` on Postgres). Help sets are small, so resolve the user’s accessible page ids in Ruby and query with `where(id: ids)`. That keeps authorization out of SQL.
- **Contexts.** `pattern` holds the normalized path with placeholders (`/projects/:id/edit`). `controller_path` and `action_name` come from `recognize_path` when the admin pastes a URL, so matching survives route constraints.
- **Counters.** Cached counts on the page avoid aggregate queries on the main page; `handbook_votes` stays the source of truth.

## Entry bodies and images

Entries declare `has_rich_text :body`, so the host app must have Action Text and Active Storage installed (`bin/rails action_text:install`). The engine’s gemspec depends on both, its install notes say so, and it ships no migrations for their tables. Rows are stored with `record_type` `Handbook::Entry`, and the Trix editor handles formatting and image uploads.

- Search text: a callback copies `body.to_plain_text` into `handbook_entries.search_text`, so both databases index the same plain text.
- Rendering: `entry.body` renders through Action Text; the entry title is the anchored heading (`entry-<id>`).
- Uploads: Trix sends images to Active Storage by direct upload, using whatever storage service the host app configures.
- Dummy app: the engine’s test app needs both installed, or the specs cannot cover entries.

The Bookshelf apps have neither Action Text nor Active Storage yet, so each needs a one-time install: migrations, Trix, a storage service, and an image-processing library if you want resized images. Images on role-restricted pages get no extra protection; Active Storage’s signed links are acceptable here.

## Engine layout

The engine is named Handbook (gem `handbook`, module `Handbook`, tables `handbook_*`), so it can be published as a gem; it still mounts at `/help`, so users only ever see "help".

A mountable, isolated engine (`rails plugin new handbook --mountable`) kept in your own repo and pulled in as a path or git gem.

```text
handbook/
  app/
    models/handbook/
      section.rb  page.rb  entry.rb  context.rb  vote.rb
    controllers/handbook/
      pages_controller.rb      # show, edit, update, new, create
      sections_controller.rb   # admin ordering and CRUD
      entries_controller.rb    # inline add, edit, reorder
      contexts_controller.rb   # add or remove app-page mappings
      votes_controller.rb      # was this helpful?
      searches_controller.rb
      home_controller.rb       # top 5 most viewed, top 5 most helpful, search box
    views/handbook/
      pages/show  pages/_panel   # same content for /help, offcanvas and modal
    javascript/handbook/
      panel_controller.js        # Stimulus: opens the Turbo Frame panel
  lib/handbook/
    configuration.rb  context_resolver.rb  query_parser.rb
    search/{postgres,mysql,like}_adapter.rb
    helpers.rb                   # help_link_for_current_page, help_panel_for_current_page
  db/migrate/
  config/routes.rb
```

Routes, mounted at `/help`:

| Route | Purpose |
| --- | --- |
| `GET /` | home: sections and their pages (H3); top lists and search later. JSON with `Accept: application/json` |
| `GET /pages/:id-slug` | page with entries and anchors; `.json` for the same data, entry bodies as rendered HTML |
| `GET /pages/:id-slug/panel` | same content in a Turbo Frame for offcanvas or modal |
| `POST /pages/:id/votes` | record or change a helpfulness vote |
| `GET /search?q=` | search, filtered by the user’s roles |
| `GET /context?url=` | pages mapped to a given app URL |

Admins edit inside the help system: viewing a page they are authorized to edit shows an edit-mode toggle, with the same views rendered either way.

## Configuration API

The engine knows nothing about your user model or roles; the host app supplies four callables in an initializer.

```ruby
# config/initializers/handbook.rb
Handbook.configure do |c|
  # The engine's controllers inherit ActionController::Base, not the host's, so read the user
  # from the auth library's Rack env: Clearance below; Devise would be env["warden"]&.user
  c.current_user  = ->(controller) { controller.request.env[:clearance]&.current_user }
  c.user_roles    = ->(user) { %w[participant registrar super_admin].select { |r| user&.public_send("is_#{r}") } }
  c.can_edit      = ->(user) { user&.is_super_admin }
  c.search        = :auto            # :postgres, :mysql or :like; :auto reads the adapter
  c.count_views   = ->(user, request) { !c.can_edit.call(user) && !request.user_agent.to_s.match?(/bot|crawl|spider/i) }
end
```

- `user_roles` returns the role names matched against each section and page `roles` array. Empty `roles` means public.
- `can_edit` gates the edit-mode toggle and every write action.
- `count_views` removes the show, edit, show inflation: editors and bots are never counted.
- Layout and styling come from the host app; Bootstrap classes are used but kept in overridable partials.

A helper in the host layout, `help_link_for_current_page`, calls the context resolver with the current request and renders the help pages written for it. As built (H5), it renders a link that opens an offcanvas panel of those pages (`help_panel_for_current_page`, placed at the end of the body), or a plain link to the help home when there are none, so Help never disappears from the navbar. The modal variant isn't built, since nothing needs it yet.

A context with a route matches on its controller and action, so `/books/:id` can't claim `/books/new` just because the pattern fits. A context whose pattern no route recognizes (an SPA-only page, say) matches by pattern, and the one with the most literal segments wins.

Two behaviours follow from how the apps use help:

- Contexts match on the request path only. Query strings (page filters) are dropped before matching, so `/projects?status=open` and `/projects` resolve to the same help page.
- Help works signed out. The engine’s controllers never require authentication (a missing or hidden page is a 404 that suggests signing in, when the host sets `sign_in_path`); `current_user` may be `nil`, and `user_roles` then returns an empty list, which matches only pages with empty `roles`. Pages such as how to log in or recover a password are simply left public. Anonymous votes use a signed cookie token and anonymous views are deduplicated by session.

Roles sit behind a small adapter (`user_roles` and `can_edit`). The Bookshelf apps share one role shape, so one adapter covers them all, and an external gem would let each host app supply its own.

## Search, votes and view counts

**Search.** A query parser turns input like `"text with space" +required -excluded other` into required terms, excluded terms, phrases and optional terms. One adapter per database then runs it against `handbook_entries.search_text` plus page and section titles:

| Adapter | Approach | Caveat |
| --- | --- | --- |
| MySQL | `MATCH ... AGAINST (? IN BOOLEAN MODE)`; the syntax already supports `+`, `-` and quoted phrases | minimum token length and stopword defaults silently drop short words |
| Postgres | `to_tsquery` built with `&`, `!` and `<->` for phrases | needs a GIN index on a tsvector column or expression |
| LIKE | one `LIKE` per term | no ranking; for tests, SQLite and tiny installs |

Results are filtered to pages the user’s roles allow before they are shown, including the snippets.

As built (H7): Postgres and LIKE only (the MySQL adapter waits for a host that needs it). Unsigned terms filter only when nothing is required, and otherwise rank. Postgres builds each entry’s weighted vector with its page and section titles at query time, with no GIN index: an index on one table can’t cover text from three, and help is small enough to scan. Results are grouped by page.

**Votes.** One vote per user or anonymous token, changeable. Rank “most helpful” by a Wilson lower bound. It is the low end of a confidence interval on the helpful share, so a single 1-of-1 vote cannot top the list and the score rises as votes accumulate.

**View counts.** Count only `GET` requests to a page’s show action, and skip:

- users for whom `can_edit` is true, which removes the show, edit, show inflation
- the first show after an update redirect (a flash flag); as built, editors never count, and only editors update, so this needs no flag
- prefetch requests and obvious bots
- repeat views from one session inside a short window

Increment with `update_counters` so concurrent views do not race. If you later want “most viewed this month”, add a `handbook_page_views` log table as an option.

**Top 5 lists.** Both lists (most viewed, most helpful) are filtered by the user’s roles, so restricted page titles never leak through the home page.

## Build order and open questions

1. Install Action Text and Active Storage in the first Bookshelf app and the engine’s dummy app
2. Models, migrations and admin CRUD with ordering
3. Role-gated pages at `/help` with entries and anchors
4. Contexts: URL paste, `recognize_path` normalization, `help_link_for_current_page`
5. Turbo Frame panel for offcanvas and modal
6. Votes, view counting and the home page lists
7. Search with the MySQL and Postgres adapters
8. Versioning, then localization

Decided:

- Build it for the Bookshelf apps first, from scratch; the original system is no longer available.
- First app: `community_bookshelf`.
- Active Storage uses local disk.
- Contexts match paths only.
- Public pages are viewable and votable by anonymous users.
- “Most helpful” ranks by Wilson lower bound.
- Entry bodies use Action Text and Active Storage from the host app, because entries need images.
- Roles go through a small adapter; the Bookshelf apps share one role shape.
- Images on restricted pages get no extra protection.

Open questions:

- [ ] Draft the initial `community_bookshelf` help entries: sections, pages and entries, starting with how to log in and recover a password.

The original system is gone, so the cheapest next step is to build steps 1 to 3 in one Bookshelf app and see whether the engine feels worth keeping. Add contexts, votes and search once that app is using it.

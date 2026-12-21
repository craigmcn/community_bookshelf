# Plan: clear the open issues and build the help engine

Dec 19, 2026

Scope: the 16 open community_bookshelf issues, and the help engine through step 7 of `design.md`. Anything that comes up while porting to bookshelf-islands, bookshelf-api or bookshelf-spa is logged there as a new issue, not added here.

## How to go fast

1. **Batch issues by file, not by number.** The 16 issues fit into 6 fix PRs and 5 API slices, and each touches one area.
2. **Copy fixes back instead of redoing them.** bookshelf-islands#168 and #182 already contain tested fixes for #267, #273, #274, #275, #277, #285 and part of #276. Port the code and tests back here.
3. **Run two tracks at once.** Track A (issues) and Track B (help engine) touch different files: B mostly adds new ones. Use one git worktree per track. Only the layout, routes, Gemfile and `package.json` overlap, and those merges are trivial.
4. **Trim help engine v1.** Postgres and LIKE search only; the MySQL adapter, versioning and localization wait until a host needs them. Keep the engine in this repo as a path gem (`engines/handbook`), and move it to its own repo only when bookshelf-islands adopts it.
5. **Don't keep #219 in lockstep with the siblings.** Lockstep (Plan A) adds each contract slice only when the paired api/spa feature is built, and that is what makes #219 slow. Add the remaining slices here now. The port issues already exist in bookshelf-api and bookshelf-spa (for example api#81, api#82, spa#36, spa#37).

## Before starting

- The current branch, `dependabot/bundler/minor-and-patch-3a7f48cb4d`, also holds `18de482 test(e2e): wait for follow, unfollow and delete`. Merge or split it first so every new branch starts from a clean `main`.
- Commit `doc/help-engine/` (design, draft, this plan) as the first commit of the H1 branch.

## Track A: issues

### Wave 1: four independent PRs, in any order

| PR | Issues | Notes |
|---|---|---|
| A1 `fix/goodreads-import-hardening` | #267, #273, #274, #275, #276, #277, #281 | Port `goodreads_import.rb` and its tests from islands#168: each row in its own transaction (`requires_new`), decode UTF-16/Windows-1252, reject NUL in the header, strict dates, ISBN validation, `UnrecognizedFile`, and `lower(?)` on both sides. New work here: #276 parts 2 and 3 (check the member's own active readings first), and #281 `<br>` → newline. Afterwards, comment on islands#171 and #173 with the reference fix. |
| A2 `fix/shelf-export-and-layout` | #268, #278, #280 | Escape formula cells in the CSV export; `flex-wrap gap-2` on the My Shelf header and `.table-responsive { position: relative }`, with a 320px e2e check; `data-turbo="false"` on the sign-in form, or skip storing non-HTML return URLs. |
| A3 `fix/admin-role-guards` | #272, #284 | Guard against the sole admin dropping their own admin role in `update_roles_with_audit!`, rechecked in the transaction (flash on the website, 422 on the API). Store the target's email in the `update_roles` details and render roles as `member → moderator`. Decide whether to backfill old rows (I'd leave them). |
| A4 `fix/api-500s` | #270, #285 | Enums with `validate: true` and an inclusion check on `is_review_public`; `success?` and `is_a?(Hash)` guards in `work_detail` (port of islands#182). |

### Wave 2: each depends on a Wave 1 PR

| PR | Issues | After | Notes |
|---|---|---|---|
| A5 `perf/goodreads-import` | #279 | A1 (same file) | Award badges once at the end, index `books.isbn`, add an expression index on `lower(title), lower(author)`, then measure 2,000 rows again. If it still takes more than about 10s, cap the row count. An Active Job with a "your import finished" notification is the fuller fix, but it changes the UX the siblings must copy, so do it only if the cap isn't enough. |
| A6 `test/openapi-contract` | #271 | A4 | `openapi_first` (or `committee`) in the API tests, failing on fields the schema doesn't list. Land it before the #219 slices so each slice is checked automatically. |

### Wave 3: finish #219, one PR per slice

Each slice adds routes, jbuilder views, `doc/openapi.yaml` paths, contract-test coverage and an entry in `doc/api-guide.md`, then files any port issues the siblings don't already have.

| Slice | Endpoints | Notes |
|---|---|---|
| A7 auth and account | sign-up, password reset (request and update), account show/update (multipart avatar), delete (password plus sole-admin guard, cookie-only), email confirmation (resend and confirm) | The largest slice. Extend the throttles in `rack_attack.rb` to the new JSON sign-up and reset paths. |
| A8 people | `GET /users/:id`, followers, following, `GET /feed` | |
| A9 catalog | `tag` and `sort` on `GET /books`, similar, recommended, series show | Covers the gap noted in #219's last comment. |
| A10 data | CSV export, Goodreads import (multipart), API tokens (cookie-only) | After A1 and A5, so the API uses the hardened importer. |
| A11 admin | audit logs, dashboard trends | After A3, so the audit log format is final. Close #219 when this merges. |

## Track B: help engine

| PR | Design step | Contents |
|---|---|---|
| H0 (no code) | open question | Done (Dec 20): the first entries drafted from the three guides (now `db/help/*.yml`, contexts included) and checked against the routes and views. It also fixed two stale member-guide claims (books added by hand, a single regenerable API token). |
| H1 `feat/help-engine-scaffold` | 1 | Done (#303), including the Bookshelf roles adapter. Enable Action Text (`require "action_text/engine"`, `action_text:install`, `trix` and `@rails/actiontext` through esbuild). Add `blob:` to the CSP's `img_src` for Trix upload previews. Override `active_storage/blobs/_blob.html.erb` to link the original blob, because the default partial asks for a resized variant, which needs `image_processing` and libvips, and avatars already avoid that dependency. Scaffold `engines/handbook` (`rails plugin new handbook --mountable`) as a path gem with the configuration API. |
| H2 `feat/help-models` | 2 | Done: the five tables, models, slugs, editor CRUD with ordering, direct uploads limited to editors, and the dummy app's configuration. Engine controllers keep the `current_user` callable (no `parent_controller`; see CLAUDE.md). Not mounted in the host yet: H3 does that with the layout. The five `handbook_` tables (not versions), models, slugs (`to_param`), and editor CRUD with ordering. Limit Active Storage direct uploads (which Trix uses) to help editors, since the stock endpoint takes uploads from anyone. Give the dummy app a `Handbook.configure` with a stub `current_user`, since `user_for` raises without one. Decide first whether engine controllers keep reading the user from the Rack env or inherit a configurable `parent_controller` (Devise's pattern). |
| H3 `feat/help-pages` | 3 | Done: mounted at `/help` in the host layout (`main_app.` helpers, `HandbookHostLayout`, overridable rich-text asset partials), public role-gated home and page views with entry anchors, JSON for both, an editor edit mode, **Edit Help** in the Admin menu, and `db/help/*.yml` loaded by `handbook:import` on every server boot (`bin/docker-entrypoint`) and from the seeds, matched by key so in-app edits and deletions survive. Still to do when bookshelf-api mounts it: its adapter needs a bearer-token fallback, since token callers aren't in the Clearance session and would read as signed out; token-authenticated votes need forgery protection skipped (the engine keeps `ActionController::Base`'s), and with no session there views aren't deduplicated (H6). **Checkpoint:** use it for a while and decide whether the engine is worth keeping, as `design.md` suggests. |
| H4 `feat/help-contexts` | 4 | Done: contexts recognized against the host's routes (`Handbook::RouteRecognizer`), matched by controller and action, or by pattern where no route matches (`ContextResolver`). Editors add them by pasting a URL on a page's edit form; `db/help` lists them as `contexts:`. `GET /help/context?url=` answers HTML or JSON, and `help_link_for_current_page` puts a Help dropdown in the navbar. |
| H5 `feat/help-panel` | 5 | Done: the navbar's Help opens a Bootstrap offcanvas (`help_panel_for_current_page`) listing the page's help, each loaded into a Turbo Frame from `/help/pages/:id/panel`. The engine's `handbook-panel` Stimulus controller loads it on open and closes it before Turbo caches the page. No modal variant: nothing needs one yet. |
| H6 `feat/help-votes-views` | 6 | Done: "Was this page helpful?" on pages and in the panel (signed-in users by `voter_id`, others by a signed cookie set on their first vote; rate-limited), view counting (once per page per session in 30 minutes; no editors, bots or prefetches), and the home's most viewed and most helpful (Wilson) lists, role-filtered. |
| H7 `feat/help-search` | 7 | Done: the query parser, a Postgres full-text adapter and a LIKE adapter, `/help/search` (HTML and JSON) with marked snippets, and a search box on the help home. No GIN index after all: each entry is searched with its page and section titles, which an index on one table can't cover, and help is small enough to scan. |
| H8 `test/help-e2e` | | Done: Playwright specs for role-filtered help, role-dependent page help, editing an entry and adding an app URL; `doc/e2e_parity_scenarios.md` regenerated; port issues bookshelf-islands#197, bookshelf-api#126 and bookshelf-spa#54. Documenting the help JSON in `doc/openapi.yaml` is #311. |

**Help content as data.** `db:seed` creates only roles in production (#250), but help content is real content that every environment needs. Keep the entries in `db/help/*.yml` (Markdown bodies converted to Action Text on import) and load them with an idempotent `bin/rails handbook:import` (done in H3; it never overwrites a record edited in the app unless `OVERWRITE=1`). All three apps can then load the same file, which keeps them indistinguishable.

### Draft corrections (for H0)

- Auth is Clearance, not Devise: `/sign_up`, `/sign_in`, `/passwords/new`, `/users/:user_id/password/edit`. Sign Out is in the account dropdown.
- There is no review-flagging queue and no `/moderation`. Moderators use `/admin/readings` (the Reviewed Readings queue) and delete comments and posts inline. Rewrite "Handling flagged reviews" from `moderator-guide.md`.
- The admin area is `/admin` (dashboard), `/admin/users`, `/admin/readings` and `/admin/audit_logs`. Role editing allows several roles at once; the sole-admin guard (#272) belongs in the entry.
- Books are added through Open Library search (`/book_search`) as well as `/books/new`. Members can add books; only moderators and above can edit or delete them, and deleting a book cascades to readings, buddy reads and clubs.
- The draft has no pages for features the guides cover: lists (shelves), DNF and re-reads, Community Readings, follows and the feed, likes and comments, buddy reads, clubs (spoiler gating), challenges, streaks and badges, stats, notifications, import/export, account settings, email confirmation and API tokens.

## Order of work

```
Track A:  A1 ─┬─ A5 ─────────────┐
          A2  │                  ├─ A10
          A3 ─┼──────────────────┼─ A11
          A4 ─┴─ A6 ─ A7 ─ A8 ─ A9
Track B:  H0 ─ H1 ─ H2 ─ H3 ─ H4 ─ H5 ─ H6 ─ H7 ─ H8
```

Wave 1 PRs are small and independent, so they could run as parallel agents in separate worktrees if you want that; otherwise work through them in order. Track B is sequential, since each step builds on the last.

## Decisions (Dec 19, 2026)

1. **#219 drops lockstep.** The remaining slices land here now; the siblings port them later.
2. **The help engine answers JSON from H3 on** (pages, search, context, votes), so bookshelf-api can mount it for bookshelf-spa.
3. **Only admins edit help.**
4. **#279: cap the row count first.** Move to a background job only if the cap isn't enough.
5. **#284: old audit rows stay as they are.** No backfill.
6. **The engine has its own dummy app from the start.**
7. **The help JSON stays at `/help`** (Dec 21, #311). `doc/openapi.yaml` documents it with path-level servers, and bookshelf-api mounts the engine at `/help` too. It reads the session cookie only.
8. **Editing gets JSON endpoints** (Dec 21, #311), so bookshelf-spa can edit help like the other apps. The reading endpoints are documented first, the editor endpoints in a second PR.

# Community Bookshelf

A Rails 8 community reading-list app where members track books, log readings, and write reviews. Moderators/admins manage content via a scoped admin dashboard.

## Bookshelf family

This repo is one of three apps that should be **indistinguishable to a user** and keep **feature parity**:

- **community_bookshelf** (this repo): out-of-the-box Rails, enhanced with Turbo and Stimulus as far as is reasonable. The reference implementation, and essentially feature complete. It changes only when work on a sibling turns up something it should have.
- **bookshelf-islands**: the same app, with Turbo/Stimulus replaced by React "islands" as far as is reasonable.
- **bookshelf-api + bookshelf-spa**: together the same app. An out-of-the-box Rails API serving community_bookshelf's `/api/v1` contract (`doc/openapi.yaml`, cookie or token auth), plus a React SPA. The contract is backend-neutral, so a non-Rails backend (e.g. PHP) could replace bookshelf-api.

If work in any repo adds or changes a feature, process (CI, security config, observability) or architecture, the others get the equivalent, each in its own idiom (a Turbo Frame here is a React island in bookshelf-islands). File the port issues in each sibling's GitHub Project. The shared e2e scenarios (below) are the indistinguishability check.

## Tech Stack

- **Ruby** 4.0.5 / **Rails** 8.1.3
- **Database**: PostgreSQL
- **Authentication**: Clearance gem
- **Authorization**: Pundit (policy classes)
- **Frontend**: Hotwire (Turbo + Stimulus), Bootstrap 5, esbuild + Sass via propshaft
- **External API**: Open Library (book search + cover images via Faraday)
- **Background jobs / Cache**: solid_queue, solid_cache (DB-backed)
- **File uploads**: Active Storage, local disk service (`config/storage.yml`) in every environment
- **Rich text**: Action Text (Trix), used by the help engine's entries; see Help engine (Handbook) below
- **Mailers**: `ApplicationMailer`/`UserMailer`/`NotificationsMailer` via Action Mailer; `letter_opener` in development, `:test` delivery in test; shared `layouts/mailer.html.erb` carries inline-CSS branding used by every transactional email
- **Pagination**: Pagy (`~> 43.6`), Bootstrap-styled nav via `@pagy.series_nav(:bootstrap)`
- **Charts**: Chartkick (view helpers) + Chart.js (JS renderer, bundled via esbuild — `import "chartkick/chart.js"` in `app/javascript/application.js`), `groupdate` gem for month-bucketed trend queries
- **Import/export**: `csv` gem (removed from Ruby's default gems since 3.4, so it's an explicit Gemfile dependency) backs shelf CSV export and Goodreads CSV import
- **JSON API**: `jbuilder` (views) + `rack-attack` (rate limiting) back `/api/v1/*` — see JSON API section below
- **Testing**: Minitest + Capybara (system tests); Playwright for cross-app e2e parity checks (see below)
- **CI**: GitHub Actions (Brakeman, bundler-audit, StandardRB, full test suite vs PostgreSQL, Playwright e2e)
- **Deployment**: Docker + Kamal + Thruster

## Setup

```sh
bin/setup          # install deps, create/migrate DB, seed
bin/dev            # start web + esbuild watch + CSS watch (via Procfile.dev)
```

## Common Commands

```sh
bin/rails test                          # full test suite
bin/rails test test/models/user_test.rb # single file
bin/rails test:system                   # Capybara system tests

bin/rails routes                        # list all routes
bin/rails db:migrate                    # run pending migrations
bin/rails db:rollback                   # undo last migration
bin/rails db:seed                       # roles; demo data only in development/test (#250)
bin/rails db:seed:verify_rerun          # re-seed; fails if any table's row count changes (#251)

bin/rubocop                             # lint (StandardRB via standard + standard-rails)
bin/rubocop -a                          # auto-correct safe offenses
bin/rubocop -A                          # auto-correct all offenses (includes unsafe)
bundle exec brakeman                    # security scan

yarn build                              # compile JS
yarn build:css                          # compile Sass

yarn test:e2e                           # Playwright e2e (starts its own server, see below)

(cd engines/handbook && bin/rails db:test:prepare && bin/rails test)  # help engine tests (own dummy app)
```

## Domain Model

### Core Tables
- **books** — `title`, `author`, `cover_url`, `added_by_id` (FK → users), `series_id`/`series_position` (optional FK → series)
- **series** — `name` (globally unique)
- **readings** — `user_id`, `book_id`, `status` (enum), `rating` (enum), `review`, `deleted_at` (soft delete)
- **users** — Clearance authentication (email, encrypted_password, tokens), plus `name`/`bio` (self-service profile), `avatar` (Active Storage attachment), `email_confirmed_at`/`email_confirmation_token` (informational-only confirmation, not enforced)
- **roles** — `name`: `member | moderator | admin`
- **role_assignments** — join table users ↔ roles (users can hold multiple roles)
- **tags** — `name` (globally unique), `category` (`genre | mood | pace`, default `genre`)
- **taggings** — join table books ↔ tags (unique per book/tag pair)
- **favorite_genres** — join table users ↔ tags (unique per user/tag pair); user-declared favorite genres, distinct from `taggings` which is book-scoped
- **shelves** — `user_id`, `name` (unique per user/name)
- **shelf_books** — join table shelves ↔ books (unique per shelf/book pair)
- **reading_challenges** — `user_id`, `year`, `goal` (unique per user/year, `goal > 0` check constraint)
- **user_badges** — `user_id`, `badge_key`, `awarded_at` (unique per user/badge_key); `badge_key` is validated against the hardcoded `Badge::DEFINITIONS` registry, not a database-backed `badges` table
- **follows** — `follower_id`/`followed_id` (both FK → users, unique per pair); DB check constraint blocks self-follows
- **activities** — `user_id`, `reading_id`, `action` (`added_book | started_reading | finished_reading | reviewed`); feeds `/feed`
- **review_likes** — `user_id`, `reading_id` (unique per pair); likes on a reading's public review
- **review_comments** — `user_id`, `reading_id`, `body`; comments on a reading's public review
- **buddy_reads** — `book_id`, `initiator_id`/`partner_id` (both FK → users), `status` (`pending | accepted | declined | cancelled | completed`, default `pending`); DB check constraint blocks self-pairing
- **buddy_read_messages** — `buddy_read_id`, `user_id`, `body`; flat per-pair discussion thread
- **clubs** — `book_id`, `created_by_id` (FK → users), `name`, `description`
- **club_memberships** — join table clubs ↔ users (unique per pair)
- **club_posts** — `club_id`, `user_id`, `body`, `spoiler` (boolean, default `false`)
- **notifications** — `recipient_id`/`actor_id` (both FK → users), `notifiable` (polymorphic: `Follow` | `ReviewComment` | `ClubPost` | `BuddyRead` | `BuddyReadMessage`), `notification_type`, `read_at`, `digested_at`

### Enums
```ruby
# Reading#status
want_to_read: 0, reading: 1, finished: 2

# Reading#rating
one: 1, two: 2, three: 3, four: 4, five: 5
```

### Soft Deletes
Readings use `deleted_at` for soft deletes. Default scopes exclude deleted records; use `Reading.unscoped` or `with_deleted` if you need them.

## Authentication & Authorization

### Clearance
- `ApplicationController` includes `Clearance::Controller`
- Use `require_login` before_action to protect routes
- `current_user` is always available (nil if signed out)
- `ApplicationController#store_location` overrides Clearance's to store only HTML pages as the post-sign-in return location, and clears any older one otherwise. Turbo fetches the redirect after sign-in and silently drops a non-HTML response such as the CSV export, which left the sign-in form on screen (#280)
- Test helper: `sign_in_as(user)` (defined in test_helper.rb)
- Test fixture password: `"correct-horse-shelf"` (all fixture users)
- `remember_token` cookie: `secure_cookie = force_ssl` and `same_site = :lax` in `config/initializers/clearance.rb`, matching the Rails session cookie (#249). Still unsigned with Clearance's 1-year expiry. Fixture users have no `remember_token` (fixtures skip callbacks), so a test that needs the cookie calls `reset_remember_token!` first

### Pundit
- `ApplicationController` includes `Pundit::Authorization`; `authorize` is called explicitly per action (not enforced via a `verify_authorized` after_action) — every controller that acts on a model, including ones that only ever touch `current_user` directly rather than a `params[:id]` (`AccountsController`, `EmailConfirmationsController#create`), calls `authorize` via a matching policy, so a missing check anywhere raises `Pundit::NotAuthorizedError` instead of failing silently
- One policy per model in `app/policies/` — all default to `false`
- Roles checked via `current_user.member?`, `.moderator?`, `.admin?`, `.moderator_or_above?`
- Pundit errors are rescued in ApplicationController (renders 403)

### Role Hierarchy
```
admin > moderator > member (default for new users)
```
Users can hold multiple roles simultaneously. Helper methods on User:
- `member?` / `moderator?` / `admin?` — checks for that specific role
- `moderator_or_above?` — moderator OR admin

## Routes

```
GET  /books              BooksController#index       (public)
GET  /books/:id          BooksController#show        (public)
POST /books              BooksController#create      (member+)
PATCH /books/:id         BooksController#update      (moderator+)
DELETE /books/:id        BooksController#destroy     (moderator+)

resources :readings      ReadingsController           (owner or moderator+)
POST /readings/:id/reread ReadingsController#reread   (owner only, finished readings; shelf row's one-click re-read)

GET  /book_search        BookSearchController#index   (Turbo Frame search)

resource :account        AccountsController           (signed-in only; always acts on current_user)
resources :api_tokens, only: [:index, :new, :create, :destroy]  ApiTokensController  (signed-in only, scoped to current_user)
resource :email_confirmation, only: [:create]         (resend, signed-in only)
GET  /confirm_email/:token  EmailConfirmationsController#confirm  (public)
GET  /users/:id          ProfilesController#show       (any signed-in user)
GET  /users/:id/followers, /users/:id/following  ProfilesController#followers/#following
resource :follow, nested under /users/:user_id  FollowsController#create/#destroy
GET  /feed                ActivitiesController#index    (signed-in only)
resource :review_like, resources :review_comments, nested under /readings/:reading_id
resources :buddy_reads      BuddyReadsController         (participant-only; index/new/create/show/update)
resources :messages, nested under /buddy_reads/:buddy_read_id  BuddyReadMessagesController#create
resources :clubs             ClubsController               (any signed-in user can view; creator/moderator can edit/delete)
resource :membership, resources :posts, nested under /clubs/:club_id  ClubMembershipsController, ClubPostsController
resources :reading_challenges, only: [:index, :new, :create, :edit, :update]  ReadingChallengesController  (scoped to current_user, like AccountsController)
GET  /stats               StatsController#show           (signed-in only; scoped to current_user, like /feed)
GET  /notifications, PATCH /notifications/:id, PATCH /notifications/mark_all_read  NotificationsController  (signed-in only; scoped to current_user, like /feed)
GET  /readings/export     ReadingsController#export      (signed-in only; scoped to current_user, like /feed)
resource :goodreads_import, only: [:new, :create]  GoodreadsImportsController  (signed-in only; scoped to current_user, like /feed)

namespace :admin
  /admin/dashboard       AdminDashboardController     (moderator+)
  /admin/readings        AdminReadingsController      (moderator+; DELETE soft-deletes in place via Turbo Stream)
  /admin/users           AdminUsersController         (admin only)

namespace :api do namespace :v1
  resources :books       Api::V1::BooksController     (GET is public, writes token- or cookie-authenticated; policy tiers same as HTML BooksController)
  resources :readings    Api::V1::ReadingsController  (token- or cookie-authenticated; policy tiers same as HTML ReadingsController)
```

## Testing Conventions

- **Framework**: Minitest (test/unit style, not RSpec)
- **Fixtures** over factories — all fixtures in `test/fixtures/`
- **Parallel** test execution (parallel workers = CPU count)
- Controller tests use `sign_in_as(users(:member))` / `sign_in_as(users(:admin))`
- Always test the three permission tiers: unauthenticated, member, moderator/admin
- System tests use Capybara + Selenium

### Fixture Users
| Fixture | Role | Password |
|---|---|---|
| `users(:member)` | member | correct-horse-shelf |
| `users(:moderator)` | moderator | correct-horse-shelf |
| `users(:admin)` | admin | correct-horse-shelf |

## Key Patterns

### Adding a new policy check
1. Add method to `app/policies/<model>_policy.rb`
2. Call `authorize @record` (or `authorize @record, :custom_action?`) in controller
3. Add fixture-based tests in `test/controllers/<model>s_controller_test.rb`

### Admin-only features
Inherit from `Admin::BaseController` — it enforces `moderator_or_above?` and provides `require_admin!`.

### Open Library integration
`OpenLibraryService.search(query)` returns an array of hashes with `:title`, `:author`, `:cover_url`, `:open_library_key`, or `[]` when Open Library errors, rate-limits or replies with something unexpected (Faraday doesn't raise on an error status). `OpenLibraryService.work_detail(key)` (description and subjects, backfilled when a book is added) returns `{}` the same way, including for a reply that isn't a JSON object. The `BookSearchController` serves results into a Turbo Frame (`#book-search-results`). The Stimulus controller (`book_search_controller.js`) debounces input at 300ms.

### NUL bytes in requests
`NullByteGuard` (`lib/middleware/null_byte_guard.rb`, inserted before `ActionDispatch::Cookies` in `config/application.rb`) returns a 400 for any request with a NUL byte in its decoded path, query or body params (keys and values), Clearance's `remember_token` cookie (other cookies aren't DB keys, and a stray one set on a parent domain shouldn't lock a browser out), or `request.authorization` (which includes Rails' `X-HTTP_AUTHORIZATION` fallbacks): `{"error": ...}` under `/api/`, `public/400.html` otherwise. Postgres can't store NUL, so a NUL bound into any query (search, sign-in, Rack::Attack's token lookup, the remember-token cookie) used to raise `ArgumentError` and 500 (#246). Uploaded files are skipped, since binary content legitimately contains NUL. It parses params with Rails' own parser (cached in the env, so controllers don't parse twice), and a malformed body falls through to Rails' usual handling. Because that parse happens before routing, a per-action `skip_parameter_encoding`/`param_encoding` would be silently ignored; nothing uses them today, so move the guard's param check into a controller hook first if one is ever needed. It closes multipart tempfiles itself (it sits upstream of `Rack::TempfileReaper`) and logs one `NullByteGuard: 400` line per rejection, since no controller runs to log the outcome. `lib/middleware` is excluded from autoloading because middleware is wired up at boot.

### Sign-in and password-reset throttles
`config/initializers/rack_attack.rb` throttles `POST /session` and `POST /api/v1/session` per IP (10/min) and per normalized email (5/min), and `POST /passwords` per IP (5/min) and per email (3 per 15 min, since each request sends mail) (#248). Paths are matched after `route_path` drops any `.format` suffix (the routes accept one, so `/session.html` must count). The email is read with Rails' own parser (so JSON bodies count), from the field each endpoint's controller uses (`session[email]`, top-level `email` for `/api/v1/session`, `password[email]`), and normalized with Clearance's `User.normalize_email` so spacing variants of one address share a bucket. Per-email limits are a deliberate trade-off: anyone can briefly lock a known address out of sign-in or resets, which is accepted at these short windows. The shared `throttled_responder` returns `{"error": ...}` under `/api/` and `public/429.html` otherwise. Test env's `:null_store` cache means no throttle ever fires in tests or e2e; `test/integration/sign_in_throttle_test.rb` swaps in a `MemoryStore` to exercise them.

### Asset builds
Changes to JS or CSS require `yarn build` / `yarn build:css` (or keep `bin/dev` running). Compiled output lands in `app/assets/builds/`.

### Discovery & search (catalog + "My Shelf")
- `BooksController#index` / `ReadingsController#index` each support `q` (ILIKE title/author search; read through the `SearchQuery` concern's `search_query`, which treats an array/hash `q` as no search instead of raising, and views echo the cleaned `@query`, never raw `params[:q]`), `sort` (see each controller's `SORT_OPTIONS` constant), and pagination via `pagy` (`ApplicationController`/`Api::V1::BaseController` include `Pagy::Method`; views render nav directly on the pager object via `@pagy.series_nav(:bootstrap)`). The same goes for `sort`/`status`/`rating`/`tag`: links, `selected` checks and echoed text use the validated `@sort`/`@status`/`@rating`/`@tag_query`, because a raw hash param (`sort[k]=x`) is unpermitted and `*_path` raises turning it into a query string (#253).
- `ReadingsController#index` additionally filters by `status`, `rating`, and `tag` (via the reading's book). Every paginated order (catalog, shelf, feed, notifications, audit log, and the `/api/v1` lists) ends with an `id` tiebreaker (in each catalog/shelf `SORT_OPTIONS` entry, running the same direction as the main key); `Notification.recent`/`AuditLog.recent` carry it in the scope, and nullable sort columns use `NULLS LAST`. Without the tiebreaker, tied rows can shift between Pagy's LIMIT/OFFSET pages. The shelf's empty state keys off `@filters_applied` (filters that actually narrowed the query), not raw param presence, since unknown `status`/`rating` values are ignored.
- Tags have a `category` (genre/mood/pace, see Domain Model above); `Book#tag_list` / `#mood_list` / `#pace_list` are per-category virtual attributes on the book form — each only touches taggings for its own category when assigned, so partial updates leave the other categories alone. `Tag#name` is unique across categories, so `Book#tag_names_fit_their_category` rejects, with a form error, a name that's already another category's tag or that appears in two lists in one submission. Otherwise `find_or_create_tag` would silently reuse the wrong-category tag (#184). `User#favorite_genre_list` has the same guard for non-genre names. Its reader (and the profile page) filter to `.genre`, so a favourite misfiled before the fix can't be resubmitted and block every profile save; the next save's sync drops it.
- `Book#similar_books` and `Book.recommended_for(user)` rank by shared-tag count (no ML/vector infra) — the former excludes the book itself, the latter excludes books already on the user's shelf and seeds from books the user finished or rated 4-5 stars.

### Account & profile
- `User#display_name` (`name.presence || email`) is used wherever a user's contributions are attributed publicly (book "Added by", Community Readings) — admin-only views (`admin/users`, `admin/readings`) still show the real `email` since admins need it for account management.
- `AccountsController` (edit/update/destroy on `current_user`) and `EmailConfirmationsController#create` are backed by `UserPolicy` (`record == user`) even though neither ever takes a `params[:id]` — the policy pins that invariant with the same authorization layer every other model uses, rather than leaving it as an unenforced assumption in the controller body. `EmailConfirmationsController#confirm` has no policy (public, token-authenticated, not ownership-based).
- Email confirmation is informational-only, not enforced: `User#send_email_confirmation` (also an `after_create` callback) generates a token, stamps `email_confirmation_sent_at`, and delivers `UserMailer#email_confirmation` via `deliver_later`; nothing blocks an unconfirmed user from signing in or using any feature. `EmailConfirmationsController#create` (resend) refuses if already confirmed or if `User#email_confirmation_on_cooldown?` (`RESEND_COOLDOWN`, 1 minute) is true — otherwise the route itself had no limit on regenerating tokens/re-sending mail, independent of the UI hiding the resend button once confirmed. New accounts created programmatically without a real inbox (the deleted-user placeholder, seeded demo accounts) set `skip_confirmation_email = true` before saving.
- Self-service account deletion (`AccountsController#destroy`) requires re-entering the current password (`current_user.authenticated?`) and refuses if `User#sole_admin?` is true (raises `User::SoleAdminError` if called directly) — otherwise it would permanently lock every `/admin` route with no recovery path short of a console. Otherwise calls `User#delete_account!`: reassigns the user's contributed catalog books to `User.deleted_placeholder` (a lazily-created system account, email `deleted-user@community-bookshelf.invalid`, excluded from admin listings/counts via the `excluding_deleted_placeholder` scope and from direct `admin/users/:id` access) in a transaction, explicitly destroys the user's readings via `Reading.unscoped` (readings' default scope hides soft-deleted rows from the `dependent: :destroy` association, so a soft-deleted one left behind would otherwise still reference the user's id and fail the final `destroy!` on its FK), then destroys the user, cascading to shelves/role_assignments via existing `dependent: :destroy`. `sign_out` must run *before* `delete_account!` — Clearance's `sign_out` writes a fresh `remember_token` to the current user, which raises `FrozenError` against an already-destroyed record if the order is reversed.
- `User.deleted_placeholder`'s `find_by || create!` rescues both `ActiveRecord::RecordNotUnique` and `ActiveRecord::RecordInvalid` and retries via `find_by!` — concurrent first-time calls can lose the race either at the DB's unique index or at the `uniqueness: true` validation depending on exact timing (verified both are reachable), unlike a plain `rescue RecordNotUnique` which only covers one of the two.
- Avatar upload validates content type (PNG/JPEG/WEBP) and a 5MB size cap in `User`'s own `validate` callback rather than a gem (no `image_processing`/libvips dependency) — avatars render at their original resolution, constrained by CSS, not an Active Storage variant. `AccountsController#update` only purges an existing avatar when `remove_avatar=1` *and* no new avatar was submitted in the same request — otherwise a stale checked checkbox would silently discard an avatar just uploaded in that same submit.
- `User#favorite_genre_list` is a comma-separated virtual attribute mirroring `Book#tag_list` — same `find_or_create_by`/`RecordNotUnique` reuse pattern, but always creates tags as `category: "genre"` and is backed by its own join model (`FavoriteGenre`), not `Tagging` (which is book-scoped). Edited on `/account/edit`, shown on the public profile.
- `ProfilesController#show` (`/users/:id`) is any member's public profile page — `UserPolicy#show?` allows any signed-in user (unlike `edit?`/`update?`/`destroy?`, which stay pinned to `record == user` for `AccountsController`). Excludes the deleted-user placeholder via `excluding_deleted_placeholder` (404s if requested directly). Shows finished/currently-reading counts and up to 5 recent reviews where `is_review_public?` — private reviews never appear here even to the profile's own readings list, since this view has no owner-only branch.

### Social — follows
- `Follow` (`follower_id`/`followed_id`, both FK to `users`) backs `User#following`/`#followers` (`has_many :through`) and `User#following?`. A DB check constraint (`follower_id <> followed_id`) plus a model validation both block self-follows — the constraint is the real guard (defense at the DB layer, consistent with the uniqueness index also being DB-enforced), the validation exists so a self-follow attempt renders a normal `unprocessable_content`/error path instead of a raw `ActiveRecord::StatementInvalid`.
- `FollowsController` (`POST`/`DELETE /users/:user_id/follow`, nested under the profile route) always resolves `@followed_user` from `params[:user_id]`, never a `Follow` id — `destroy` looks it up via `current_user.active_follows.find_by!`, so a user can only ever unfollow their own follow relationship. `FollowPolicy#create?` additionally blocks following yourself at the authorization layer (belt-and-suspenders with the DB constraint above).

### Social — activity feed
- `Activity` (`user_id`, `reading_id`, `action` — `added_book`/`started_reading`/`finished_reading`/`reviewed`) is written by `Reading` callbacks, not created directly: `after_create` always logs `added_book`; `after_update` logs `started_reading`/`finished_reading` on `saved_change_to_status?`; `reviewed` only fires when a *blank* review becomes present *and* `is_review_public?` — editing existing review text, or making a review public without changing its text, does not re-fire it, so the feed doesn't spam on every edit.
- `Reading#soft_delete` explicitly destroys its `activities` before setting `deleted_at` — soft delete doesn't run `dependent: :destroy` (that only fires on a real `destroy`), so without this a soft-deleted reading's activity would keep showing in followers' feeds pointing at a reading the owner believes they removed.
- `/feed` (`ActivitiesController#index`) queries `Activity.where(user: current_user.following)` — no policy class; it's inherently scoped to the signed-in user's own follow list, not a specific authorizable record. Activity entries link to the book, not the reading itself — `ReadingPolicy#show?` doesn't grant followers access to someone else's reading page.

### Social — likes & comments on reviews
- `ReadingPolicy#show?` was widened from owner-or-moderator to also allow any signed-in user when the reading has a public, non-blank review (`is_review_public? && review.present?`) — a blank review with the (default-true) `is_review_public` flag stays owner/moderator-only, since opening the page on that flag alone would leak dates/progress/format for readings the user never intended to share. The moderator branch is a separate `||` term, not gated by the deleted/public checks, so moderators keep the pre-existing ability to view a soft-deleted reading's show page (e.g. from `admin/readings`).
- `ReviewLike`/`ReviewComment` both belong to `reading` (not `book`) — likes/comments are on a specific member's review, not the book. `ReviewLikePolicy#create?`/`ReviewCommentPolicy#create?` re-check `is_review_public? && review.present?` independently of `ReadingPolicy#show?` (a moderator can view a private review's page but still shouldn't be able to like/comment on it as if it were public). Comment deletion allows the author or `moderator_or_above?`, matching the moderation pattern used elsewhere; likes only the liker (no moderator override — a like isn't abuse-prone the way a comment body is).
- `Reading#soft_delete` also destroys `review_likes`/`review_comments` (same reasoning as `activities` above — soft delete skips `dependent: :destroy`).

### Social — buddy reads
- `BuddyRead` (`book_id`, `initiator_id`/`partner_id`, `status`: `pending`/`accepted`/`declined`/`cancelled`/`completed`, default `"pending"`) is a private pairing between two members reading one book together — MVP scope, not full progress-sync: each participant's own `Reading` still tracks their own status/progress as normal. A DB check constraint blocks `initiator_id == partner_id`, mirroring `Follow`'s no-self pattern.
- `BuddyReadPolicy` gates everything on `record.participant?(user)` (true if `user` is either `initiator` or `partner`) — there's no moderator override, since this is a private two-person space, unlike reviews/clubs which are public-by-default. `BuddyReadsController#update` doesn't blindly apply `params[:status]`: only the *partner* can move `pending` → `accepted`/`declined` (the initiator can't accept their own invite), either participant can `cancel` from `pending` or `accepted`, and only `accepted` → `completed` is allowed — invalid combinations are silently no-ops (redirects without changing state) rather than raising, since this is a small fixed state machine, not a full workflow gem.
- `BuddyReadMessage` is a flat per-pair discussion thread (`buddy_read_messages`, ordered by `created_at`) — no threading/replies, matching the "MVP: paired reading + shared thread" scope decision over full synced-progress milestones. `BuddyRead#messageable?` (`!declined? && !cancelled?`) gates both `BuddyReadMessagePolicy#create?` and the message form — a declined or cancelled pairing stops accepting new messages, but `pending`/`accepted`/`completed` can still be messaged (invites and post-completion remarks are both legitimate).
- The buddy-reads index view always renders both `initiator.display_name` and `partner.display_name` (not a conditional "other participant" helper) — Bullet's N+1 detector flags an eager-loaded association that a request path never touches, and a per-row conditional (`other_participant(current_user)`) only ever touches one side of the `includes(:initiator, :partner)`, tripping it. `BuddyRead#other_participant` is still used on the show page, where only one side is displayed per request.
- `BuddyReadsController#show` doesn't eager-load `book`/`initiator`/`partner`. They're single `belongs_to` records, so `includes` saves no queries, and the page only ever shows one participant (`other_participant`), so Bullet flags whichever side goes unused as an unused eager load. An earlier re-query with `.includes(:book, :initiator, :partner)` raised for every initiator viewing their own buddy read. The new e2e buddy-read spec caught it, since the controller tests never rendered `show`. Matches bookshelf-islands.
- `Book has_many :buddy_reads, dependent: :destroy` (added alongside `readings`/`taggings`/`shelf_books`, which all follow the same pattern) — without it, deleting a book that's ever had a buddy read created for it (in any status; buddy reads are never cleaned up on decline/cancel/complete) would raise an unhandled `ActiveRecord::InvalidForeignKey`, since `BooksController#destroy` calls `@book.destroy!` unrescued.

### Social — book clubs
- `Club` centers on one `book` (not a general standing group) — creating one auto-joins the creator via an `after_create` callback (`ClubMembership`), so `club.members` is never empty. `ClubPolicy#index?`/`#show?` are open to any signed-in member (clubs are discoverable/joinable by anyone, unlike `BuddyRead`); `#update?`/`#destroy?` are creator-or-moderator, the same pattern as comment/post moderation elsewhere.
- Spoiler gating on `ClubPost#visible_to?(user)` is **status-based**, not page/chapter-based — a post flagged `spoiler` stays hidden from a member until they have a `Reading` with `status: finished` for the club's book (checked live via `Reading.exists?`, not cached on the membership). This was a deliberate scope decision: `Reading` only has a status enum, no page/percent-threshold field fine-grained enough to gate per-chapter, so a real "you've read past this point" mechanic was out of scope. The post's own author and moderators always see it regardless of their reading status.
- `ClubPostPolicy#create?` requires `record.club.member?(user)` — posting is membership-gated even though *viewing* the club (and its non-spoiler posts) isn't, matching the "join to participate, browse to preview" pattern implied by the club index/show being open to all signed-in users.
- `User#delete_account!` reassigns `created_clubs` to the deleted-user placeholder, the same treatment as `books` — without it, `destroy!` hit `ActiveRecord::InvalidForeignKey` via `clubs.created_by_id` for anyone who'd ever created a club (reproduced directly before fixing). `User has_many :club_posts, dependent: :destroy` similarly closes the same failure mode via `club_posts.user_id` for anyone who'd ever posted in one — neither had a caught test until both were added here.
- `Book has_many :clubs, dependent: :destroy` closes the same gap on the book-deletion side — without it, `BooksController#destroy`'s unrescued `@book.destroy!` raised `ActiveRecord::InvalidForeignKey` via `clubs.book_id` for any book with a club. The cascade continues through `Club`'s memberships/posts and each post's polymorphic `notifications` (no FK there, so a missed link would orphan rows rather than raise).
- `ClubsController#index` computes member counts with one grouped `ClubMembership.where(club_id: ...).group(:club_id).count` query rather than `club.members.count` per row in the view. `ClubsController#show` precomputes `@viewer_has_finished_book` once and passes it into `ClubPost#visible_to?(user, viewer_has_finished_book:)` — every spoiler post on the same club/viewer would otherwise run an identical `Reading.exists?` query.
- `ClubMembershipsController#create`/`#destroy` follow the same result-checking/idempotent pattern as `FollowsController` and `ReviewLikesController` — but note `ClubMembershipPolicy#create?` already blocks a same-request double-join (`!record.club.member?(user)`), so the `save` check there is defense against a concurrent-request race, not a reachable UI double-click path the way it is for `Follow`.

### Gamification
- `ReadingChallenge` (`user_id`, `year`, `goal`) is one member-set book-count goal per calendar year (unique per user/year). `#books_finished_count` queries `user.readings.finished.where(finished_on: ...)` for that year live rather than caching a counter — the same "compute on read" tradeoff `Book#similar_books`/`User#current_streak` make elsewhere, and cheap at this scale. `ReadingChallengePolicy` pins ownership (`record.user == user`) the same way `ShelfPolicy` does; `ReadingChallengesController` is scoped to `current_user.reading_challenges` like `ShelvesController`, so a non-owner id 404s before `authorize` is ever reached.
- `User::STREAK_GAP_DAYS` (30) is the max gap between two consecutive finished books for `User#current_streak` to still count them as one streak — deliberately book-based, not calendar-day-based (no "did you read today" tracking exists, only finish dates), so tiers read as "N books in a row" rather than "N-day streak". A most-recent finish older than the gap window itself resets the streak to zero, even though it was once part of one.
- `Badge` is a plain-Ruby registry (`Badge::DEFINITIONS`), not a database table — there's no admin UI to manage badges, and each definition is just a name/description plus a `criteria` lambda checked against a `User`. `UserBadge` (`user_id`, `badge_key`, `awarded_at`, unique per user/badge_key) is the only DB-backed piece; its `badge_key` is validated against `Badge::DEFINITIONS` so a typo'd or removed key can't be persisted.
- Badges are awarded by `User#award_badges!`, which only ever adds rows — once earned, a badge is never revoked (e.g. editing a challenge's goal upward after completion doesn't strip the `challenge_completed` badge). It's called from `Reading`'s `after_save` (`saved_change_to_status? || saved_change_to_review?` — covers finishing a book, DNF, and adding a review) and from `ReadingChallenge`'s `after_save` (covers a challenge becoming completed on creation/edit without a new reading event, e.g. lowering the goal below an already-met count). The `challenge_completed` criteria reads `user.reading_challenges.reload`, not the bare association — on `user.reading_challenges.create!`, Rails inserts the record (running its `after_save`) *before* appending it to the cached target, so a bare read inside that callback misses the very challenge being created. The controller's `build` + `save` path doesn't hit this (`build` adds to the target first), but console/seed/test `create!` calls do.
- Streak, badges, and the current year's challenge progress render in two places: privately on `/account/edit` (via `AccountsController#edit`'s `@user`) and publicly on `/users/:id` (`ProfilesController#show` sets `@current_streak`/`@badges`/`@current_year_challenge` off `@profile_user`) — mirroring how favorite genres and finished/reading counts are already shown in both places.

### Stats & analytics
- `/stats` (`StatsController#show`) is the personal stats page — no policy class, inherently scoped to `current_user` like `ActivitiesController`'s `/feed`. Its three chart datasets are computed on `User`: `#genre_breakdown` (finished-book genre tag counts, via `Tag.genre.joins(books: :readings).merge(Reading.finished)`), `#books_finished_by_month` and `#pages_read_by_month` (both `group_by_month(:finished_on, last: 12)` off `readings.finished`, the latter summing `books.page_count`).
- `groupdate`'s `group_by_month(..., last: 12)` always backfills every month in the range with a zero count, so a hash's presence/size can't be used to detect "no data yet" — `books_finished_by_month`/`pages_read_by_month` are always non-empty even for a user with zero finished readings. `StatsController#show` computes a separate `@has_finished_readings` (`readings.finished.where.not(finished_on: nil).exists?`) for the view's empty-state checks on those two charts; `genre_breakdown`'s hash is genuinely empty with no matching tags, so it doesn't need the same treatment.
- Charts render via Chartkick + Chart.js (`pie_chart`/`column_chart`/`line_chart` view helpers) — the JS side is wired with a single `import "chartkick/chart.js"` in `app/javascript/application.js` (this subpath import self-registers the Chart.js adapter and sets up the global `Chartkick` object; importing `chartkick` and `chart.js/auto` separately does not wire them together and silently renders nothing).
- The admin dashboard (`Admin::DashboardController#index`) adds three site-wide trend line charts (new users, books added, readings logged) alongside its existing totals/leaderboard, each a `group_by_month(:created_at, last: 12)` count — same backfill-zeros behavior as above, but there's no empty-state branch needed since admin trend charts are always shown regardless of whether any given month has data.

### Notifications
- `Notification` (`recipient_id`, `actor_id`, polymorphic `notifiable`, `notification_type`: `new_follower`/`review_comment`/`club_post`/`buddy_read_invite`/`buddy_read_message`, `read_at`, `digested_at`) is created by `after_create` callbacks on the source model, not directly: `Follow` notifies the followed user, `ReviewComment` notifies the reading's owner (skipped when you comment on your own review), `ClubPost` notifies every other club member (skipped for the poster), `BuddyRead` notifies the invited partner, and `BuddyReadMessage` notifies the other participant. Status changes (accept/decline/cancel/complete) deliberately don't notify. The buddy-read types match bookshelf-islands#100, which added them first. Each source model declares the reverse polymorphic association (`has_one`/`has_many :notification(s), as: :notifiable, dependent: :destroy`) so unfollowing, deleting a comment, or deleting a post also removes the notification it generated — including via `User#delete_account!`'s existing cascades through `active_follows`/`review_comments`/`club_posts`, with no extra cleanup code needed there. `User has_many :notifications, foreign_key: :recipient_id, dependent: :destroy` separately cleans up a deleted user's own inbox.
- `read_at` (viewed in-app) and `digested_at` (already included in a digest email) are tracked independently — reading a notification on the site doesn't stop it from being mailed in that day's digest, and vice versa, since a user might check email before ever opening the app.
- `/notifications` (`NotificationsController`) — no policy class, same `current_user`-scoped pattern as `/feed` and `/stats`. `#index` lists them newest-first; `#update` (the link each row points to) marks one read and redirects straight to the underlying resource (`NotificationsHelper#notification_path_for`/`#notification_url_for` map `notification_type` to the follower's profile, the reading, or the club — two variants because Rails mailer views need `_url` helpers, not `_path`); `#mark_all_read` bulk-clears everything unread. The navbar bell (`layouts/application.html.erb`) shows `current_user.notifications.unread.count`, capped at "9+", and is a Bootstrap dropdown previewing the 5 most recent notifications (same mark-read-then-redirect `button_to` rows as the inbox), a "Mark all as read" action only while anything is unread, and a "View all notifications" link. It's server-rendered per request — no Turbo Stream/polling — so it only updates on the next full-page load.
- Every list of notifications (inbox, navbar dropdown, `Api::V1::NotificationsController#index`, `NotificationsMailer#digest`) loads via `Notification.with_message_associations` — `includes(:actor, notifiable: [:club, :book, {reading: :book}, {buddy_read: :book}])`, which works on a polymorphic association because Rails' preloader groups `notifiable` by class and only applies each nested association to the types that have it. Use it for any new caller rather than a bare `includes(:notifiable)`, which N+1s on `#message`. The digest's N+1 isn't caught by Bullet (it only watches web requests), so `notifications_mailer_test.rb` compares query counts at one vs. two notifications per type instead. That count includes cached queries, because `BuddyRead` preloads twice (as an invite's notifiable and through a message) and only sometimes hits the query cache.
- `Notification#message` dereferences `notifiable` for every type except `new_follower` — Bullet's unused-eager-load heuristic flags `with_message_associations`' `:notifiable` include on a page that happens to be all-follower notifications even though the include is needed once the other types are mixed in, so it's safelisted in `config/initializers/bullet.rb` alongside the existing `Series`/`Shelf` entries.
- `SendNotificationDigestsJob` (recurring via `solid_queue`'s `config/recurring.yml`, daily) finds users with `not_yet_digested` notifications, sends each one `NotificationsMailer#digest`, and marks those specific notifications' `digested_at` — a user who reads everything in-app before the job runs still gets skipped, since the query is on `digested_at`, not `read_at`.

### Import & export
- `ReadingsController#csv_text` prefixes export cells that start with `=`, `+`, `-`, `@`, a tab or a carriage return with `'` (OWASP's CSV-injection fix), because catalog titles and reviews are user-written (#268). Apply it to any new free-text column.
- `ReadingsController#export` (`GET /readings/export.csv`, route default `format: :csv`) streams `current_user.readings` as CSV via `send_data` — no policy class, same `current_user`-scoped pattern as `/feed`/`/stats`/`/notifications`. Requires `gem "csv"` in the Gemfile; Ruby removed `csv` from the default gems bundled with Rails/Ruby itself as of 3.4, so `require "csv"` alone raises a `LoadError` without it.
- `GoodreadsImportsController#new`/`#create` (`/goodreads_import`, a singular resource) parses an uploaded Goodreads "Export Library" CSV via the `GoodreadsImport` service object — no policy class either, same scoping. Rejects a missing file and anything over `MAX_FILE_BYTES` (5MB) before parsing.
- `GoodreadsImport` matches each row to a `Book` by ISBN (`ISBN13` and `ISBN` both, validated against `ISBN_FORMAT` after stripping `=`, quotes, hyphens and spaces, so Excel junk like `9.78074E+12` or `N/A` matches nothing), then by title+author with `lower()` on both sides (Ruby's `downcase` and Postgres' `lower()` disagree on e.g. `İ`), before creating one. It looks among the member's own active readings first, then the whole catalog, so a duplicate catalog row or another copy holding the ISBN can't import a shelved book twice (#276). Goodreads wraps ISBNs as `="..."`, which needs `CSV.parse(..., liberal_parsing: true)`. Files without `Title`/`Author` headers raise `GoodreadsImport::UnrecognizedFile`, which the controller turns into an alert (#277).
- A row is skipped if the member already has an active `Reading` (default scope) of the matched book, so re-uploading is a no-op, while a book soft-deleted from the shelf is imported afresh. The shelf lookup goes through `user.readings` (default-scoped); never chain `.with_deleted`/`unscoped` onto it, because that drops the association's `user_id` scope too and would match every member's readings. Each row runs in its own savepoint (`Book.transaction(requires_new: true)`): a row that fails validation or raises (`ActiveRecordError`, `RangeError`) is counted as skipped and takes its new catalog book with it, and the rest of the file still imports (#267).
- Speed (#279): the import runs inside the request, so `MAX_ROWS` (3,000) caps a file before anything is imported (`TooManyRows`, shown as an alert); re-uploading skips imported rows, so a bigger library goes in parts. Each row costs one candidate query (`isbn IN (...) OR lower(title)/lower(author)`, both indexed) plus its inserts. The shelf check is a `Set` of shelved book ids loaded once. Rows commit in batches of `BATCH_SIZE` (50), under Postgres' 64-subtransaction cache, and badges are awarded once at the end (`Reading#skip_badge_awarding`), since `award_badges!` per row re-read the whole shelf and made big imports quadratic. A badge failure there is reported (`Rails.error.report`), not raised, since every batch has committed. Because the shelf `Set` is loaded once, a per-user session advisory lock (`pg_try_advisory_lock(LOCK_KEY, user id)`, held across the batches) refuses a second concurrent import for that member (`AlreadyRunning`, an alert); `readings` has no unique `(user_id, book_id)` index to catch it otherwise. Blank lines are skipped (`skip_blanks: true`), so they don't count toward the cap. About 3.5ms a row with production-like logging; a benchmark wrapped in one outer transaction overstates it, because every row's savepoint becomes a subtransaction.
- Dates are accepted only as `YYYY/MM/DD` or `YYYY-MM-DD` with a year of 1-9999; anything else is left blank, because `Date.parse` guesses (`5/12/23` → 2005-12-23) (#275). Page counts outside `1..2**31 - 1` are dropped. `<br/>` tags in `My Review` become newlines (#281).
- `Exclusive Shelf` maps `read`/`currently-reading`/`to-read` to `finished`/`reading`/`want_to_read`; anything else (a custom Goodreads shelf) defaults to `want_to_read` rather than raising, since a `Reading` always requires a status.
- `Reading#skip_activity_logging` (transient `attr_accessor`, not persisted) is set by `GoodreadsImport#apply_row` before every save — without it, each imported reading's `after_create` would fire `record_added_book_activity` same as a normal manual add, so importing dozens of already-read books would blast every follower's `/feed` at once. Badges still award, once per import rather than per row (see Speed above), since a badge reflects genuine reading history regardless of how it was logged.
- Uploads arrive as binary. `GoodreadsImport#normalize_encoding` decodes UTF-16LE/BE by BOM, strips a UTF-8 BOM, and decodes bytes that aren't valid UTF-8 as Windows-1252 (Excel's plain CSV), rather than scrubbing them into garbage titles in the shared catalog (#273). A file that is valid UTF-8 apart from stray bytes stays UTF-8 (only those bytes become `�`), since re-decoding all of it as 1252 would garble every other accented title. A tab-only header line (Excel's UTF-16 "Unicode Text" save) is parsed as TSV. A NUL in the header line means BOM-less UTF-16 and raises `UnrecognizedFile`; NULs elsewhere are stripped, since `NullByteGuard` skips uploaded files and Postgres can't store them.

### JSON API
- `/api/v1/books`, `/api/v1/readings` (full CRUD) are backed by `Api::V1::BaseController`, which does **not** inherit `ApplicationController`. It authenticates with a bearer token (`Authorization: Bearer <token>`) resolved against `ApiToken` (see below), or with the Clearance cookie (see Cookie auth below), and answers in JSON rather than redirecting. `current_user` on this controller tree is the token or cookie user — same method name deliberately, so the existing `BookPolicy`/`ReadingPolicy`/`policy_scope` classes work unmodified for both the HTML and API controllers with zero policy-layer changes. `Api::V1::BaseController` forces `request.format = :json` on every request regardless of `Accept` header, since this controller tree only ever renders jbuilder JSON.
- Every `/api/v1/*` action requires a valid token or cookie session, except `GET /books` and `GET /books/:id`, which are public like the HTML `BooksController` (#219): they swap `authenticate!` for `authenticate_if_present!`, which still 401s a bad token, and a signed-out caller holds only `ANONYMOUS_SCOPES` (`read:books`). Pundit failures render `{"error": "..."}` with 403 (not the HTML flow's flash+redirect); a missing/invalid token renders the same shape with 401; a token valid but missing the required scope also renders 403, with a distinct `"Token missing required scope: ..."` message.
- Error shape: `{"error": "message"}` for single-cause failures (401/403/404), `{"errors": ["msg", ...]}` for `ActiveModel::Errors#full_messages` on 422 validation failures — the two keys are the entire contract, chosen because Pundit/auth/not-found failures are always one categorical reason while model validation is inherently a list.
- `Api::V1::BooksController#create` reuses the same `OpenLibraryService.work_detail(@book.open_library_key)` enrichment as the HTML `BooksController#create`, for behavioral parity. `Api::V1::ReadingsController#destroy` soft-deletes (matching the HTML controller), not `destroy!`. Audited deletes go through the `AuditsModeratorActions` concern (`soft_delete_reading!`, `destroy_book_with_audit!`, `log_audit_action!`), included in both `ApplicationController` and `Api::V1::BaseController`, so a moderator delete gets the same `AuditLog` entry whichever tree it came through. Only deletes of someone else's reading are audited.
- `Api::V1::BooksController#index` doesn't eager-load `added_by` (its view only has the id, so Bullet would flag it). `Api::V1::ReadingsController#index` does load `book`: each row nests a `book_summary` (no tag lists, which query per book), so a shelf page needs one request, and its ETag covers the books too. `?mine=true` is how a moderator gets just their own shelf, since their policy scope is everyone's; `?book_id=` (digits only) finds your readings of one book. Both indexes key their ETag on each row (`relation.to_a`) plus `@pagy.count`, because a relation's own cache key is only SQL, row count and newest `updated_at`, so a removed row could 304. `Book#sync_tags_for_category` touches the book so tag edits bust it too. The books index preloads `tags` only after `stale?`, since a 304 never reads them and Bullet would flag it; `Book#tag_names_in` filters the preloaded tags in memory.
- `/api/v1/admin/*` (`Api::V1::Admin::BaseController`) is cookie-only via `reject_token_auth`, so a leaked admin token can't change roles. Role updates take names, not ids (ids differ between backends), JSON only, read from `request.raw_post`: Rails' deep munge turns `[null]` into `[]`, which would strip every role. `Reading.for_moderation` doesn't unscope itself (callers chain it after `with_deleted`), so it can't drop a caller's filter. `Book.most_read`, `Reading.for_moderation` and `update_roles_with_audit!` are shared with the HTML admin. `update_roles_with_audit!` raises `User::SoleAdminError` (a flash on the website, a 422 on the API) when the only admin would lose the admin role (#272); it rechecks after `Role.lock_admin!` (`SELECT … FOR UPDATE` on the admin role row), which `User#delete_account!` also takes before its own sole-admin check, so no mix of concurrent role changes and account deletions can leave zero admins. `AccountsController#destroy` rescues a recheck that fires after its own pre-check (the user is already signed out by then). Tests simulate the race with `while_taking_admin_lock` in `test_helper.rb`. Its audit details store the target's `email` alongside `from`/`to`, and `Admin::AuditLogsHelper#audit_log_details` renders them as `email: from → to` (jsonb orders keys by length, so printing the hash put `to` first) (#284). Trends, audit logs and an admin review delete (use `DELETE /readings/:id`) aren't in the contract yet.
- `ApiToken` (`user_id`, `name`, `token_digest`, `token_prefix`, `scopes` — a Postgres string array validated against the closed whitelist `ApiToken::SCOPES` (`read:books`/`write:books`/`read:readings`/`write:readings`) — `expires_at`, `last_used_at`) replaced the old single `User#api_token` column (`has_secure_token`, plaintext, unscoped, non-expiring) — a user can hold multiple named, independently-revocable tokens instead of one all-or-nothing credential. A token's plaintext value is `ApiToken::TOKEN_PREFIX` + `SecureRandom.hex(24)`; only its bcrypt digest (`bcrypt` was already a dependency via Clearance) is persisted, alongside a `token_prefix` (the literal prefix plus 8 hex chars) used both for display (`cb_a1b2c3d4…`) and to narrow `ApiToken.authenticate`'s DB lookup by an indexed column before the deliberately-slow bcrypt comparison runs. `ApiToken.generate!` is the only way to obtain the plaintext — it's set on a non-persisted `plaintext_token` accessor on the returned instance, shown to the user exactly once (`flash[:new_token]` on `ApiTokensController#create`, mirroring the old `flash[:api_token]` one-time-reveal pattern) and never stored or retrievable again.
- `Api::V1::BaseController#require_scope!(scope)` gates each action on `@current_api_token.scopes.include?(scope)`, called from a `before_action` in `Api::V1::BooksController`/`Api::V1::ReadingsController` (`read:*` for `index`/`show`, `write:*` for `create`/`update`/`destroy`/`bulk`) — this runs *before* `set_book`/`set_reading` and is a separate, coarser check from Pundit's `authorize`/`policy_scope` calls ("can this token even attempt this?" vs. "can this user do this to this record?"); both must pass.
- `ApiTokensController` (`/api_tokens`, index/new/create/destroy) is scoped to `current_user.api_tokens` like `ReadingChallengesController` is to `current_user.reading_challenges` — a non-owner token id 404s before `authorize` is reached. `ApiTokenPolicy` pins `record.user == user`, same pattern as `ReadingChallengePolicy`. Revoking a token (`destroy`) is a hard delete — there's no `revoked_at`/soft-delete column, since at this scale "revoked" and "gone" are the same thing. `User has_many :api_tokens, dependent: :destroy` covers cleanup on account deletion with no extra code in `delete_account!`.
- Rate limiting via `rack-attack` (`config/initializers/rack_attack.rb`) throttles `/api/*` per-token (120 req/min), not per-IP, since every successfully-authenticated request already carries a token — plus a secondary per-IP throttle (30 req/min) on requests with no valid token, guarding the token check itself from brute-forcing. `Rack::Attack.verified_api_token` resolves the bearer value's prefix against `ApiToken.active.exists?(token_prefix:)` before either throttle keys on it (keying on the prefix, not the full secret, since a throttle check has no need to run the slow bcrypt comparison) — bucketing on the raw header instead (caught in Copilot PR review on #110) would let an attacker dodge both throttles by sending a different garbage token on every request: each string gets its own untouched "api/token" bucket, and the header is never blank, so "api/ip-unauthenticated" never engages either. No exemption for moderator/admin tokens — a runaway script is equally disruptive regardless of the token owner's role. `rack-attack`'s Railtie auto-registers its middleware; no explicit `config.middleware.use` needed.
- **Cookie auth (#219):** `/api/v1` also accepts the Clearance cookie. `Api::V1::BaseController#authenticate!` uses token auth whenever `request.authorization` is present (an invalid token is a 401, never a cookie fallback); otherwise it uses `request.env[:clearance]`'s user and, on writes, `verify_csrf_token!` checks `X-CSRF-Token` with `valid_authenticity_token?` (called directly, so it's enforced even though test env disables forgery protection). A cookie session gets every scope (`current_scopes`). `Api::V1::SessionsController` (`GET`/`POST`/`DELETE /api/v1/session`) is cookie-only (an `Authorization` header is a 403), and `create` takes JSON only (415 otherwise) so a cross-site form can't do a login CSRF. It renders only after Clearance's `sign_in` returns, because Clearance rotates the CSRF token after the block runs. Rack::Attack's `verified_api_client` applies the same precedence, bucketing cookie requests as `user:<id>` in `api/token`; `set_rate_limit_headers` reports whichever matching throttle is closest to its limit. CORS allows credentials for the `API_CORS_ORIGINS` allow-list, which `ApiCorsConfig.allowed_origins` limits to `https://` origins plus `http://localhost` (a scheme-less, plain-http or `*` entry raises at boot). The CORS test builds `Rack::Cors` with the real `ApiCorsConfig.apply`. The SPA must be deployed same-site. The sign-in throttle reads the email from merged `parameters` (query string over body), matching what the controllers read. A signed-out SPA's `GET /api/v1/session` 401 counts toward `api/ip-unauthenticated` (30/min per IP), so many users behind one NAT share that budget; raise it if that ever bites.
- **Contract test (#271):** `test/support/openapi_contract.rb` (loaded by `test_helper.rb`) checks every `/api/v1` response an integration test receives against `doc/openapi.yaml`, with `json_schemer`. An undocumented path (unless it 404s because nothing routes it), an undocumented status, a field the schema doesn't list, a body where the spec documents none (or none where it documents one, except a 304), and a non-JSON media type all fail the test, so the API tests double as contract tests and a spec change must match the code. It uses a strict copy of the spec: `additionalProperties: false` on every object that lists properties, with each object `allOf` merged first (OpenAPI 3.0 has no `unevaluatedProperties`); parts that define the same property raise rather than silently keeping one. Statuses any operation can return (400 from `NullByteGuard`, 429) live once in the spec's root `x-common-responses`. In OpenAPI 3.0.3 `nullable: true` doesn't extend an `enum`, so a nullable enum lists `null` too. `OPENAPI_COVERAGE=1 PARALLEL_WORKERS=1 bin/rails test test/controllers/api` lists documented operations no test saw succeed, so their success bodies are never checked (none today); with parallel workers it says so instead of listing everything. `test/lib/openapi_contract_test.rb` tests the checker itself.
- No API versioning beyond `v1` exists yet — `Api::V1::BaseController` is the only version; a breaking change would need a new `Api::V2` namespace rather than mutating `v1` in place.
- `test_helper.rb`'s `auth_headers(user, scopes: ApiToken::SCOPES)` (default: every scope) generates a fresh `ApiToken` per call via `ApiToken.generate!` and returns the `Authorization` header — tests that need to verify scope enforcement pass a narrower `scopes:` list.

### Help engine (Handbook)
- `engines/handbook` is a mountable, isolated engine (`Handbook::`, gem `handbook`, named to be publishable as a RubyGem), pulled in as a path gem and mounted at `/help`; `doc/help-engine/plan.md` has the build order (H1–H3 done; contexts from H4) and `contexts-draft.md` the app-page map H4 loads.
- It runs on the host's bundle: there's no engine Gemfile or lockfile, `bin/rails` and `test/dummy/config/boot.rb` point `BUNDLE_GEMFILE` at the root Gemfile, and the dummy app requires only Rails and `handbook` (not `Bundler.require`, which would load Clearance, Bullet and the rest). Its tests run in their own process (`bin/rails db:test:prepare`, then `bin/rails test`, since its `bin/rails` can't chain them), as a separate CI step, against `handbook_dummy_test`. The Dockerfile copies only the gemspec and `lib/handbook/version.rb` before `bundle install` (so engine edits keep the gem layer cached); `.dockerignore` leaves out engine tests. `postcss.config.js` purges against the engine's views too.
- `config/initializers/handbook.rb` is the Bookshelf adapter. `current_user` reads Clearance's session from `request.env[:clearance]`, since `Handbook::ApplicationController` inherits `ActionController::Base`, not the host's controller; the engine has no default and raises `Handbook::ConfigurationError` until it's set. Every signed-in user holds the `member` help role (`User#member?` means "neither moderator nor admin", so it can't be used), plus `moderator`/`admin` from their actual roles; only admins edit (`can_edit`). `Handbook::Configuration` rejects a non-callable or an unknown search adapter, and never calls `user_roles`/`can_edit` for a signed-out visitor.
- Models (H2): `Handbook::Section` → `Page` → `Entry` (`has_rich_text :body`; `search_text` is its plain text, refreshed on save), plus `Context` (H4) and `Vote` (H6). Tables are `handbook_*`, installed here with `bin/rails handbook:install:migrations`; the dummy app runs the engine's own migrations. Concerns: `Positioned` (`positioned_within :section_id`; new records and records moved to another parent go last, `move(:up/:down)` swaps with the neighbour under a row lock and renumbers the siblings 1..n, so tied positions can't make it skip, then touches the parent), `RoleGated` (`roles` is a JSON array, not a Postgres array, so the engine stays MySQL-portable; its `[]` default lives in the model, since MySQL can't default a JSON column; empty means public, a page is only as visible as its section, and a role outside `available_roles` is a validation error, while the form still shows stored ones so a save can't drop them) and `Slugged` (`to_param` is `id-title`; entry anchors are id-only, `entry-<id>`, since a `#fragment` must match exactly). Postgres `json` has no equality operator, so a `DISTINCT` or `UNION` over these tables must select ids first. Editor routes (`sections`, `pages`, `entries`: CRUD plus `PATCH .../move`) all go through `require_help_editor!` (403); `sections#index` is the editor's outline. `available_roles` lists the roles the forms offer. Engine tests name the user in an `X-Test-User` header (the dummy initializer); a test that swaps the configuration saves `Handbook.config` and puts it back with `Handbook.config =`.
- Reading help (H3): `/help` (`home#index`, sections with a page the visitor may read) and `/help/pages/:id` are public and answer JSON too (send `Accept: application/json` for the index, since `/help.json` falls outside the mount; pages take `.json`), so bookshelf-api can mount the engine. `Page.visible_to(roles)` filters in Ruby (JSON roles have no portable containment query); a page the visitor can't see is a 404, so restricted titles never leak, and editors see everything. Editors get an edit mode (`?edit=1`); entry and page saves land back on the page in edit mode, moves stay in the outline (`/help/sections`, linked as **Edit Help** in the Admin menu).
- Help renders in this app's layout (`c.layout = "application"`). Every route helper in `layouts/application.html.erb` goes through `main_app.` (bare ones resolve against the engine's routes on help pages), and so does the avatar (`main_app.rails_blob_path`). `HandbookHostLayout` (in `app/controllers/concerns`, not `app/helpers`, where `helper :all` would put its `current_user` in front of Clearance's) gives the engine's controllers the layout's `current_user`/`signed_in?` and `NotificationsHelper`. The engine's empty `handbook/shared/_rich_text_styles` and `_rich_text_editor` partials are overridden in `app/views/handbook/shared/` to load `actiontext.css` (pages and the entry form) and `rich_text.js` (the entry form only); Turbo runs a new head script on navigation, which a headless-browser check confirmed loads Trix.
- Help content lives in `db/help/*.yml` (one file per section, Markdown bodies in `Handbook::Markdown`'s subset; unsupported block syntax raises). `bin/rails handbook:import` runs on every server boot (`bin/docker-entrypoint`, after `db:prepare`, which seeds only a new database) and from `db/seeds.rb`. Records match by key (the path of parameterized titles from the file, or an explicit `key:`), and `handbook_imports` keeps every key ever imported, with a digest of the record as imported: a record untouched in the app since then takes the file's changes, one edited in the app (renamed included) is reported and left alone unless `OVERWRITE=1`, and one deleted in the app (its row's `record_id` nulled) isn't recreated. A new key adopts an unclaimed record with the same title in its parent; a repeated or empty key fails the import. On boot a failed import is logged and the server still starts. `test/lib/help_content_test.rb` keeps the shipped files importable.
- Host tests load the engine's fixtures too (Rails adds `engines/handbook/test/fixtures` to `fixture_paths`), so any YAML under that directory, `files/` included, must be a fixture: the importer's sample files live in the engine's `test/lib/help_files`. Bullet safelists `Handbook::Entry#rich_text_body`, since a one-entry page reads as an unused eager load.
- Engine controllers read the user through the `current_user` callable rather than inheriting a configurable `parent_controller` (Devise's pattern), decided in H2: the host's `ApplicationController` has a global `require_login` that every public help action would have to skip, and bookshelf-api's base controller requires a token; a callable reads Clearance's session here and a bearer token there.
- Action Text: Trix and `@rails/actiontext` are their own esbuild entry, `app/javascript/rich_text.js` (about 300KB), for editor pages to include through `content_for :head`; they're not in `application.js`. `actiontext.css` is likewise its own stylesheet, for pages that show rich text. `app/views/active_storage/blobs/_blob.html.erb` links the original image, because the stock partial asks for a variant (no `image_processing`/libvips here); only `ActiveStorage.web_image_content_types` get an `<img>`, since SVG is served as a download. `HelpEditorUploads` (included into `ActiveStorage::DirectUploadsController` by `config/initializers/direct_uploads.rb`, in `to_prepare`) limits direct uploads to help editors, since the stock endpoint takes anyone's and Trix is its only client here; anything else that wants direct uploads must widen it. The CSP's `img_src` allows `blob:` for Trix upload previews.

## Playwright e2e (cross-app parity)

`yarn test:e2e` runs the Playwright suite in `e2e/`. `playwright.config.js`'s `webServer`
boots `bin/e2e_server`, which builds JS/CSS, resets the test DB (`db:test:prepare
db:fixtures:load`), backfills `remember_token` for fixture users (fixtures skip AR
callbacks, so Clearance's `before_create` token generator never runs — without this,
a real browser sign-in can never authenticate), and starts Rails on port 3000 in
`RAILS_ENV=test` with `OPEN_LIBRARY_STUB=1`. That env var makes
`config/initializers/open_library_stub.rb` register a WebMock stub for
`openlibrary.org/search.json` so book search doesn't depend on the live API.

These specs define the shared parity contract, which is also implemented in
`bookshelf-islands` (same scenarios, React-island UI instead of Turbo Frames/native
selects) and, against a real backend, in `bookshelf-spa`/`bookshelf-api`. The scenario
list, by exact `test()` name, is in `doc/e2e_parity_scenarios.md`. Regenerate it when a
spec is added or renamed, and port the scenario to the siblings. Same fixture
data across all four repos (`member@example.com` / `moderator@example.com` /
`admin@example.com`, password `correct-horse-shelf`, books "The Great Gatsby"/"1984") —
keep spec *outcomes* aligned across repos when adding new scenarios here.

Runs single-worker/serial (`e2e` tests mutate a shared Postgres DB, unlike Minitest's
per-test fixtures — there's no transaction rollback between Playwright tests). Tests
that change fixture-owned state revert it before finishing (see the role-edit test in
`e2e/admin.spec.js`) so re-running the suite against the same DB stays idempotent.

Two gotchas when writing specs here:
- **Turbo Frame reloads.** Search/filter submits and "Clear" links on the books and My Shelf indexes reload the whole results frame, including the form. Wait for the URL or results to change before typing into the next control, or the reload wipes it.
- **Prefetch race on edit forms.** Opening an edit form from a link can race Turbo's link prefetch, which morphs the form back to its original values. `waitForLoadState("networkidle")` before interacting.

Running `bin/rails test` after an e2e run can fail with fixture foreign-key errors, because e2e leaves non-fixture rows (e.g. activities) behind in the shared test DB. Run `RAILS_ENV=test bin/rails db:test:prepare` first.

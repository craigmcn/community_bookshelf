# API Guide

A JSON API for the book catalog and reading logs, for anyone who wants to
script against their own data or build an external tool against this
instance. It covers the same books/readings functionality as the website —
see the [Member Guide](member-guide.md), [Moderator Guide](moderator-guide.md),
and [Admin Guide](admin-guide.md) for the equivalent web features and who can
do what.

This guide is prose; for a machine-readable contract (client codegen,
Postman/Insomnia import, or just poking at endpoints interactively) see the
[OpenAPI spec](openapi.yaml), also served live at `/api/docs/openapi.yaml`.
An interactive Swagger UI explorer is at `/api/docs`.

## Getting a token

Tokens are created from `/api_tokens` (linked from **API Access** on
`/account/edit`). You can hold multiple tokens at once — one per script or
integration — each independently revocable:

- Give it a name, pick which **scopes** it needs (`read:books`,
  `write:books`, `read:readings`, `write:readings`, `read:shelves`,
  `write:shelves`, `write:follows`, `read:reading_challenges`,
  `write:reading_challenges`, `read:stats`, `read:clubs`, `write:clubs`,
  `read:buddy_reads`, `write:buddy_reads`, `read:notifications`,
  `write:notifications`, `read:tags`, `read:favorite_genres`,
  `write:favorite_genres`, `write:review_likes`, `write:review_comments`),
  and optionally an expiration (30 days, 90 days, 1 year, or never).
- The full value is shown exactly once, right after creation — copy it
  immediately. The list afterward only ever shows a short prefix
  (`cb_a1b2c3d4…`), enough to tell your tokens apart, never the full secret.
- Click **Revoke** on any token to kill it immediately — this only affects
  that one token, not any others you've created.

Treat every token like a password: anyone who has it can act as you, within
whatever scopes it was granted (and, if you're a moderator or admin, with
those permissions too).

### Scopes

| Scope | Grants |
|---|---|
| `read:books` | `GET` requests to `/api/v1/books` |
| `write:books` | `POST`/`PATCH`/`DELETE` on `/api/v1/books` |
| `read:readings` | `GET` requests to `/api/v1/readings` |
| `write:readings` | `POST`/`PATCH`/`DELETE` on `/api/v1/readings` (including `/bulk`) |
| `read:shelves` | `GET` requests to `/api/v1/shelves` |
| `write:shelves` | `POST`/`PATCH`/`DELETE` on `/api/v1/shelves` and its nested `/books` (add/remove) |
| `write:follows` | `POST`/`DELETE` on `/api/v1/users/:user_id/follow` |
| `read:reading_challenges` | `GET` requests to `/api/v1/reading_challenges` |
| `write:reading_challenges` | `POST`/`PATCH` on `/api/v1/reading_challenges` |
| `read:stats` | `GET` requests to `/api/v1/stats` |
| `read:clubs` | `GET` requests to `/api/v1/clubs` |
| `write:clubs` | `POST`/`PATCH`/`DELETE` on `/api/v1/clubs`, its nested `/membership`, and its nested `/posts` |
| `read:buddy_reads` | `GET` requests to `/api/v1/buddy_reads` |
| `write:buddy_reads` | `POST`/`PATCH` on `/api/v1/buddy_reads` and `POST` on its nested `/messages` |
| `read:notifications` | `GET` requests to `/api/v1/notifications` |
| `write:notifications` | `PATCH` on `/api/v1/notifications/:id` and its nested `/mark_all_read` |
| `read:tags` | `GET` requests to `/api/v1/tags` |
| `read:favorite_genres` | `GET` requests to `/api/v1/favorite_genres` |
| `write:favorite_genres` | `POST`/`DELETE` on `/api/v1/favorite_genres` |
| `write:review_likes` | `POST`/`DELETE` on `/api/v1/readings/:reading_id/review_like` |
| `write:review_comments` | `POST`/`DELETE` on `/api/v1/readings/:reading_id/review_comments` |

A request with a token missing the required scope gets a `403` — the same
status a Pundit permission failure returns, but with a distinct message
(`"Token missing required scope: ..."`) so you can tell the two apart.
Scope checks and Pundit's role/ownership checks are independent: a token
needs both the right scope *and* the signed-in user needs the right
role/ownership to succeed.

## Making a request

A script sends its token in an `Authorization` header:

```sh
curl -H "Authorization: Bearer <your-token>" https://<host>/api/v1/books
```

Browsing the catalog (`GET /api/v1/books` and `GET /api/v1/books/:id`) is
public, as on the website, so those two work without one. Everything else
requires a valid token or session cookie, and gets a `401` without it. An
invalid token is always a `401`, on those two as well.

## Signing in with a cookie (browser apps)

A browser app (such as the bookshelf SPA) can sign in with the same session
cookie the website uses, instead of holding a token:

| Method | Path | What it does |
|---|---|---|
| POST | `/api/v1/session` | Sign in with `{"email": ..., "password": ...}` (JSON only). Sets the cookie and returns `{user, csrf_token}` |
| GET | `/api/v1/session` | The signed-in user and a CSRF token, or `401` when signed out |
| DELETE | `/api/v1/session` | Sign out |

- **CSRF:** every cookie-authenticated `POST`, `PATCH`, `PUT` or `DELETE`
  must send the `csrf_token` in an `X-CSRF-Token` header. A missing or stale
  one gets `403 {"error": "Invalid CSRF token"}`. Signing in issues a new
  token, so use the one from the latest response.
- **Scopes:** a cookie session can do everything the website can, so it
  holds every scope.
- **Cookie-only:** the session and admin endpoints refuse an
  `Authorization` header with a `403`, so a leaked token can't open a browser
  session or change anyone's roles.
- **Precedence:** if a request sends an `Authorization` header, only the
  token is used. An invalid token is a `401`, with no fallback to the cookie,
  and token requests need no CSRF header.
- **Same site only:** the app must be served from the same site as the API
  (the same registrable domain, e.g. `app.example.org` and
  `api.example.org`, or one origin). The cookie is `SameSite=Lax`, so
  browsers won't send it cross-site. Add the app's origin to
  `API_CORS_ORIGINS`, and send requests with `credentials: "include"`.
  Every origin on that list can make signed-in requests, so list only
  origins trusted with users' sessions. Entries must be `https://` origins,
  apart from `http://localhost` for development.
- **Cookies:** the CSRF token is tied to a session cookie that's separate
  from `remember_token`, so keep every cookie the API sets. Signing in
  anywhere, including on the website, issues a new token.
- **Rate limits:** cookie requests share the same 120/min per-client limit as
  tokens, counted per user. Sign-in is also limited per IP and per email.

## Base URL and versioning

All endpoints live under `/api/v1/`. There's only one version right now; a
future breaking change would arrive as `/api/v2/` rather than changing `v1`
in place.

## Response shape

Every response is JSON. A single resource looks like:

```json
{
  "id": 42,
  "title": "1984",
  "author": "George Orwell",
  ...
}
```

A list response wraps the array and adds pagination metadata:

```json
{
  "books": [ { "id": 42, "title": "1984", ... }, ... ],
  "pagination": { "page": 1, "pages": 3, "count": 52 }
}
```

### Errors

| Status | Shape | When |
|---|---|---|
| 401 | `{"error": "..."}` | Missing or invalid token, or not signed in |
| 403 | `{"error": "..."}` | Authenticated, but not allowed to do this, or (cookie auth) an invalid CSRF token |
| 415 | `{"error": "..."}` | `POST /api/v1/session` without a JSON body |
| 404 | `{"error": "..."}` | Resource doesn't exist |
| 422 | `{"errors": ["...", "..."]}` | Validation failed on create/update — one message per problem |

## Endpoints

Permissions mirror the website exactly — the same rules described in the
Member/Moderator/Admin guides apply here, just enforced against your token
instead of a signed-in session.

### Books

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/books` | Anyone, signed in or not |
| GET | `/api/v1/books/:id` | Anyone, signed in or not |
| POST | `/api/v1/books` | Anyone with a token |
| PATCH | `/api/v1/books/:id` | Moderator or admin |
| DELETE | `/api/v1/books/:id` | Moderator or admin |
| GET | `/api/v1/book_search` | Anyone with a token |

`GET /api/v1/books` accepts an optional `q` param to search by title/author
(same as the website's catalog search), and paginates 20 at a time.

Creating a book accepts the same fields as the website's add-book form:
`title`, `author`, `cover_url`, `isbn`, `page_count`, `published_on`,
`series_id`, `series_position`, `tag_list`, `mood_list`, `pace_list`
(the last three are comma-separated strings, same as the form). Pass
`open_library_key` to auto-fill description and subjects from Open Library,
same as the website.

`GET /api/v1/book_search?q=` searches Open Library and returns `{"results":
[{title, author, cover_url, open_library_key}]}`. It needs the `read:books`
scope. If Open Library is down or rate-limiting, `results` is empty.

```sh
curl -X POST https://<host>/api/v1/books \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"book": {"title": "1984", "author": "George Orwell"}}'
```

### Readings

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/readings` | Anyone with a token — see your own; moderators/admins see everyone's |
| GET | `/api/v1/readings/:id` | The owner, a moderator/admin, or anyone if the review is public |
| POST | `/api/v1/readings` | Anyone with a token |
| PATCH | `/api/v1/readings/:id` | The owner, or a moderator/admin |
| DELETE | `/api/v1/readings/:id` | Owner, or moderator/admin — this is a soft delete, same as the website |

`GET /api/v1/readings` accepts an optional `status` param
(`want_to_read`/`reading`/`finished`/`dnf`), a `book_id`, and `mine=true`
(which limits a moderator's or admin's list to their own readings), and
paginates 20 at a time. Each reading nests its book. The list leaves out the
book's `tag_list`/`mood_list`/`pace_list`; a reading's `show` response has
them.

Creating or updating a reading accepts the same fields as the website's
reading form: `book_id`, `status`, `rating`, `review`, `is_review_public`,
`started_on`, `finished_on`, `progress_percent`, `format`.

```sh
curl -X POST https://<host>/api/v1/readings \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"reading": {"book_id": 42, "status": "reading"}}'
```

#### Bulk create

`POST /api/v1/readings/bulk` creates several readings in one request — for
importing a batch of already-read books without burning a rate-limit slot
per row. Accepts up to 100 readings per request; each one is created (or
rejected) independently, so one bad row doesn't fail the rest.

```sh
curl -X POST https://<host>/api/v1/readings/bulk \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"readings": [{"book_id": 42, "status": "finished"}, {"book_id": 7, "status": "want_to_read"}]}'
```

The response is always `200` (even if every row failed — check each row's
own `status`) and lists a result per row, in the same order as the request:

```json
{
  "results": [
    {"index": 0, "status": "created", "reading": {"id": 101, "book_id": 42, ...}},
    {"index": 1, "status": "error", "errors": ["Book must exist"]}
  ]
}
```

#### Review likes & comments

| Method | Path | Who |
|---|---|---|
| POST | `/api/v1/readings/:reading_id/review_like` | Anyone with a token, if the reading's review is public and non-blank |
| DELETE | `/api/v1/readings/:reading_id/review_like` | Anyone with a token — idempotent, unlikes your own like |
| POST | `/api/v1/readings/:reading_id/review_comments` | Same gate as liking |
| DELETE | `/api/v1/readings/:reading_id/review_comments/:id` | The comment's author, or a moderator/admin |

Both are gated on the *reading's* review being public and non-blank —
independently of whether you can otherwise view the reading, since a
moderator can view a private reading's page but still shouldn't be able
to like or comment on it as if it were public. There's no `GET` for
either — likes/comments would naturally nest under `GET
/api/v1/readings/:id` if that endpoint is ever extended to include them,
rather than getting their own listing endpoint.

```sh
curl -X POST https://<host>/api/v1/readings/101/review_like \
  -H "Authorization: Bearer <your-token>"

curl -X POST https://<host>/api/v1/readings/101/review_comments \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"review_comment": {"body": "Great review!"}}'
```

### Shelves

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/shelves` | Anyone with a token — always your own lists only, same as the website |
| GET | `/api/v1/shelves/:id` | The owner only |
| POST | `/api/v1/shelves` | Anyone with a token |
| PATCH | `/api/v1/shelves/:id` | The owner only |
| DELETE | `/api/v1/shelves/:id` | The owner only |
| POST | `/api/v1/shelves/:shelf_id/books` | The owner only — adds a book, pass `book_id` |
| DELETE | `/api/v1/shelves/:shelf_id/books/:id` | The owner only — `:id` is the shelf/book pairing's id |

Shelves are personal book-collection lists — there's no moderator override,
unlike books/readings. A shelf id that isn't yours gets a `404`, not a `403`
(same as the website — you can't tell another user's shelf exists). `GET
/api/v1/shelves/:id` nests the shelf's books; the index response doesn't
(same reasoning as readings' index above). A shelf's book list isn't
paginated, so each nested book is a *summary* — the same fields as
`GET /api/v1/books/:id` minus `tag_list`/`mood_list`/`pace_list` (each of
those runs its own query; omitting them here avoids a per-book query
fan-out on a large shelf). Fetch `GET /api/v1/books/:id` separately if you
need those.

```sh
curl -X POST https://<host>/api/v1/shelves \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"shelf": {"name": "Beach reads"}}'

curl -X POST https://<host>/api/v1/shelves/1/books \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"book_id": 42}'
```

Adding a book already on the shelf is a no-op (`201`, not a duplicate row) —
the same idempotent behavior as the website's add-to-shelf button.

### Follows

| Method | Path | Who |
|---|---|---|
| POST | `/api/v1/users/:user_id/follow` | Anyone with a token — can't follow yourself |
| DELETE | `/api/v1/users/:user_id/follow` | Anyone with a token — unfollows your own relationship |

Following someone you already follow returns `422` — unlike the website,
which treats a duplicate follow as a silent no-op with no user-facing
error, the API surfaces it explicitly so a script doesn't mistake a failed
follow for a successful one. Unfollowing is idempotent, though: calling it
when you're not following that user is still a `204`, not a `404`.

```sh
curl -X POST https://<host>/api/v1/users/42/follow \
  -H "Authorization: Bearer <your-token>"

curl -X DELETE https://<host>/api/v1/users/42/follow \
  -H "Authorization: Bearer <your-token>"
```

There's no `GET` endpoint here for a user's followers/following lists yet —
that's likely to land alongside a future `/api/v1/users/:id` profile
endpoint rather than under `/follow` itself.

### Reading Challenges

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/reading_challenges` | Anyone with a token — always your own challenges only |
| POST | `/api/v1/reading_challenges` | Anyone with a token — one per calendar year |
| PATCH | `/api/v1/reading_challenges/:id` | The owner only |

There's no `show` or `destroy` — same action set as the website. Each
challenge includes computed progress fields alongside the raw `year`/`goal`
columns: `books_finished_count`, `progress_percent` (capped at 100), and
`completed`.

`year` is only accepted on create — a challenge's year is part of its
identity (one per user per calendar year) and can't be changed afterward,
so `PATCH` only accepts `goal`; a `year` in the request body is silently
ignored, same as the website's edit form disabling the field.

```sh
curl -X POST https://<host>/api/v1/reading_challenges \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"reading_challenge": {"year": 2027, "goal": 24}}'
```

### Stats

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/stats` | Anyone with a token — always your own stats |

Returns the same three datasets as the website's `/stats` page, each as an
array rather than the website's chart-library-shaped hash:

- `genre_breakdown`: one entry per genre tag across your finished books, e.g. `{"genre": "Fantasy", "count": 5}`.
- `books_finished_by_month` / `pages_read_by_month`: always exactly 12 entries (the trailing 12 calendar months, zero-filled for months with no activity — same `groupdate` backfill behavior as the website), e.g. `{"month": "2026-08-01", "count": 3}` / `{"month": "2026-08-01", "pages": 840}`.

Unlike the website, there's no separate "have you finished anything yet"
flag — `books_finished_by_month`/`pages_read_by_month` are zero-filled
either way, so a client can just check whether every `count`/`pages` value
is zero.

```sh
curl https://<host>/api/v1/stats -H "Authorization: Bearer <your-token>"
```

### Clubs

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/clubs` | Anyone with a token — clubs are discoverable/joinable by anyone |
| GET | `/api/v1/clubs/:id` | Anyone with a token |
| POST | `/api/v1/clubs` | Anyone with a token — creating one auto-joins you |
| PATCH | `/api/v1/clubs/:id` | The creator, or a moderator/admin |
| DELETE | `/api/v1/clubs/:id` | The creator, or a moderator/admin |
| POST | `/api/v1/clubs/:club_id/membership` | Anyone with a token — join a club |
| DELETE | `/api/v1/clubs/:club_id/membership` | Anyone with a token — idempotent, leaves your own membership |
| POST | `/api/v1/clubs/:club_id/posts` | Members of that club only |
| DELETE | `/api/v1/clubs/:club_id/posts/:id` | The post's author, or a moderator/admin |

Unlike shelves and reading challenges, clubs aren't personal — any
signed-in token can browse and join any club, matching the website's
"join to participate, browse to preview" model. `POST .../membership` is
blocked (`403`) if you're already a member, before any duplicate row is
attempted; leaving is idempotent (`204` whether or not you were a member).

`GET /api/v1/clubs/:id` nests `club_posts`. A post flagged `spoiler` is
hidden from a member until they have a *finished* `Reading` for the club's
book — its own author and moderators/admins always see it regardless. A
hidden post's `body` is `null` and `hidden` is `true`; the post's other
fields (`id`, `user_id`, `spoiler`, `created_at`) are still visible, so a
client can show "someone posted, hidden until you finish" rather than the
post not existing at all.

```sh
curl -X POST https://<host>/api/v1/clubs \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"club": {"name": "Sci-Fi Society", "book_id": 42}}'

curl -X POST https://<host>/api/v1/clubs/1/posts \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"club_post": {"body": "Loving this so far!", "spoiler": false}}'
```

### Buddy Reads

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/buddy_reads` | Anyone with a token — always your own (as initiator or partner) |
| GET | `/api/v1/buddy_reads/:id` | Either participant only |
| POST | `/api/v1/buddy_reads` | Anyone with a token — can't invite yourself |
| PATCH | `/api/v1/buddy_reads/:id` | Either participant, depending on the transition (see below) |
| POST | `/api/v1/buddy_reads/:buddy_read_id/messages` | Either participant, while the pairing is still active |

A buddy read is a private two-person space — there's no moderator
override, unlike clubs/reviews. `index`/`show` nest `book` (`id`, `title`)
and both `initiator`/`partner` (`id`, `display_name`) — a client always
gets both sides, matching the website.

`PATCH` drives a small fixed state machine via a `status` param, not a
general update:

| From | `status` | Who | To |
|---|---|---|---|
| `pending` | `accepted` / `declined` | The partner only | `accepted` / `declined` |
| `pending` or `accepted` | `cancelled` | Either participant | `cancelled` |
| `accepted` | `completed` | Either participant | `completed` |

Unlike the website (which silently ignores an invalid transition), an
invalid or unrecognized `status` returns `422` with an explanatory error —
useful for a script to know its request didn't do anything.

```sh
curl -X POST https://<host>/api/v1/buddy_reads \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"buddy_read": {"book_id": 42, "partner_id": 7}}'

curl -X PATCH https://<host>/api/v1/buddy_reads/1 \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"status": "accepted"}'
```

`POST .../messages` accepts `{"buddy_read_message": {"body": "..."}}` and
is blocked once the pairing is `declined`/`cancelled` (`completed` and
`accepted` can both still be messaged).

### Notifications

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/notifications` | Anyone with a token — always your own, paginated 20 at a time |
| PATCH | `/api/v1/notifications/:id` | The recipient only — marks it read |
| PATCH | `/api/v1/notifications/mark_all_read` | Anyone with a token — marks every unread one read |

Notifications cover new followers, comments on your reviews, and posts in
clubs you belong to. Unlike the website (which marks a notification read
and redirects to the thing it's about), `PATCH /api/v1/notifications/:id`
just returns the updated notification — there's no path for a script to
follow. Instead, each notification includes `target_type`/`target_id`
(e.g. `"user"`/`42`, `"reading"`/`7`, `"club"`/`3`) so a client can build
its own follow-up request (`GET /api/v1/books/:id` doesn't apply here, but
e.g. `target_type: "reading"` maps to `GET /api/v1/readings/:id`).

```sh
curl https://<host>/api/v1/notifications -H "Authorization: Bearer <your-token>"

curl -X PATCH https://<host>/api/v1/notifications/1 -H "Authorization: Bearer <your-token>"

curl -X PATCH https://<host>/api/v1/notifications/mark_all_read \
  -H "Authorization: Bearer <your-token>"
```

`mark_all_read` returns `{"marked_read": <count>}` rather than a bare
`204`, so a script can tell how many were actually cleared.

### Tags & Favorite Genres

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/tags` | Anyone with a token |
| GET | `/api/v1/favorite_genres` | Anyone with a token — always your own |
| POST | `/api/v1/favorite_genres` | Anyone with a token — idempotent, pass an existing `tag_id` |
| DELETE | `/api/v1/favorite_genres/:id` | The owner only |

`GET /api/v1/tags` lists every tag across all three categories
(`genre`/`mood`/`pace`), optionally filtered with `?category=`; an
unrecognized category is ignored rather than erroring, returning the
unfiltered list. There's no tag creation endpoint — the website has no
dedicated tag-browsing page either, since tags are only ever created
indirectly by assigning `tag_list`/`mood_list`/`pace_list` on a book.

`favorite_genres` operates directly on the join model (`tag_id`), not
through the website's comma-separated `favorite_genre_list` form field —
pass an existing genre tag's id (from `GET /api/v1/tags?category=genre`).
Favoriting a genre you already favorite is a no-op success (`201`, not a
duplicate row), same idempotent pattern as adding a book to a shelf.
Passing a non-genre tag's id (a mood or pace tag) returns `422`.

```sh
curl "https://<host>/api/v1/tags?category=genre" -H "Authorization: Bearer <your-token>"

curl -X POST https://<host>/api/v1/favorite_genres \
  -H "Authorization: Bearer <your-token>" \
  -H "Content-Type: application/json" \
  -d '{"tag_id": 5}'
```

### Admin

| Method | Path | Who |
|---|---|---|
| GET | `/api/v1/admin/dashboard` | Admin — site totals and the five most-read books |
| GET | `/api/v1/admin/users` | Admin — every user, with their roles |
| PATCH | `/api/v1/admin/users/:id` | Admin — replace a user's roles |
| GET | `/api/v1/admin/readings` | Moderator or admin — reviewed readings, including deleted ones |

These take the session cookie only; an API token gets a `403` whatever its
scopes. `PATCH` takes a JSON body with the full list of role names, e.g. `{"user":
{"roles": ["member", "moderator"]}}`: an unknown name is a `422`, anything but
a list of strings (including a `null` entry) is a `400`, and an empty list
removes every role. To remove a review, use `DELETE /api/v1/readings/:id`.

### Help

Help is served by the help engine at `/help`, not under `/api/v1`, and answers
JSON when sent `Accept: application/json` (the same URLs answer HTML). It reads
the session cookie only: an `Authorization` header is ignored, so a token
caller reads as signed out. Pages are filtered by the visitor's roles.

| Method | Path | Returns |
|---|---|---|
| GET | `/help` | Sections and their pages, plus `most_viewed` and `most_helpful` |
| GET | `/help/pages/:id` | A page, its entries (`body_html`), the visitor's `vote` and a `csrf_token`; `404` if hidden |
| GET | `/help/context?url=/books/12` | The help pages written for an app page; `400` without `url` |
| GET | `/help/search?q=` | Matching pages with up to 3 entries each, snippets marked with `<mark>` |
| POST | `/help/pages/:id/votes` | `{"helpful": true}` records or changes the visitor's vote (`201`) |

Help editors (admins) also get the editor over JSON. Writes need `X-CSRF-Token`;
deletes and moves answer `204`; a non-editor gets a `403`. Wrap every body in its
object (`section`, `page`, `entry`, `context`): an unwrapped one is a `400`. Send
`roles` as strings only, since a `null` entry is dropped. Each page in the outline
carries its `views_count`, `helpful_count` and `unhelpful_count`. Images in an
entry are Rails-specific (Action Text attachments from an Active Storage direct
upload) and outside this contract.

| Method | Path | Does |
|---|---|---|
| GET | `/help/sections` | The outline: every section, page, entry and context, and `available_roles` |
| POST, PATCH, DELETE | `/help/sections`, `/help/sections/:id` | `{"section": {"title", "roles"}}`; an empty `roles` makes it public |
| POST | `/help/sections/:id/pages` | `{"page": {"title", "roles"}}` |
| PATCH, DELETE | `/help/pages/:id` | `{"page": {"title", "roles", "section_id"}}`; a new `section_id` moves it there, last |
| POST | `/help/pages/:id/entries` | `{"entry": {"title", "body"}}`, `body` being rich-text HTML |
| GET, PATCH, DELETE | `/help/entries/:id` | `GET` gives the editable `body` beside the readers' `body_html` |
| POST | `/help/pages/:id/contexts` | `{"context": {"url": "/books/12"}}` stores its route pattern; `422` if it isn't an app page |
| DELETE | `/help/contexts/:id` | |
| PATCH | `/help/sections/:id/move`, `/help/pages/:id/move`, `/help/entries/:id/move` | `{"direction": "up"}` or `"down"` |

A vote needs the `X-CSRF-Token` header, signed in or not: the page's
`csrf_token`, or the one from `GET /api/v1/session` (the same session token).
Signing in or out issues a new one, so fetch it again after, and remember that
fetching a page counts a view. Votes are limited to 20 a minute per IP, and that
`429` has no `X-RateLimit-*` headers. CORS covers `/help` like `/api/v1`, and
generated clients may ignore the spec's path-level server for help, so call
`/help` from the host root.

## Rate limits

To keep the API usable for everyone, requests are throttled:

- **120 requests/minute** per token.
- **30 requests/minute** per IP address for requests with no valid token or
  session cookie, which includes signed-out catalog browsing. It doesn't
  apply once you're sending a real one.

Exceeding a limit gets a `429` with `{"error": "Rate limit exceeded"}`.
There's no higher limit for moderator/admin tokens — a runaway script is
equally disruptive regardless of whose token it's using.

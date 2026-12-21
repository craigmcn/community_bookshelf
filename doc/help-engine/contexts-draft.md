# community_bookshelf help: contexts (draft)

Dec 20, 2026

The help content itself now lives in `db/help/*.yml` (one file per section; see `Handbook::Importer`), which every environment's seed loads with `bin/rails handbook:import`. Edit entries there, or in the app and then copy the change back, since the import never overwrites a record that differs. What's left here is the context map for H4, which links app pages to help pages.

"Visible to" uses the help engine's roles: **everyone** includes signed-out visitors; **members** means any signed-in user (moderators and admins hold the member role too). Context paths use `:id` for ids. A path can map to more than one page.

## Contexts

| Help page | Visible to | App path patterns |
| --- | --- | --- |
| Signing up and signing in | everyone | `/sign_up`, `/users/new`, `/sign_in`, `/session/new` |
| Recovering your password | everyone | `/passwords/new`, `/users/:id/password/edit`, `/passwords/:id/edit` |
| Browsing books | everyone | `/books`, `/books/:id` |
| Series | everyone | `/series`, `/series/:id` |
| Adding a book | members | `/books/new`, `/book_search` |
| My Shelf | members | `/readings`, `/readings/new`, `/readings/:id`, `/readings/:id/edit` |
| Reviews and privacy | members | `/readings/:id`, `/readings/:id/edit` |
| Lists | members | `/shelves`, `/shelves/new`, `/shelves/:id` |
| Importing and exporting | members | `/readings`, `/goodreads_import/new` |
| Profiles and following | members | `/users/:id`, `/users/:id/followers`, `/users/:id/following`, `/feed` |
| Buddy reads | members | `/buddy_reads`, `/buddy_reads/new`, `/buddy_reads/:id` |
| Book clubs | members | `/clubs`, `/clubs/new`, `/clubs/:id`, `/clubs/:id/edit` |
| Notifications | members | `/notifications` |
| Challenges, streaks and badges | members | `/reading_challenges`, `/reading_challenges/new`, `/reading_challenges/:id/edit` |
| My Stats | members | `/stats` |
| Account settings | members | `/account/edit` |
| API tokens | members | `/api_tokens`, `/api_tokens/new` |
| Editing and deleting books | moderators, admins | `/books/:id`, `/books/:id/edit` |
| Managing series | moderators, admins | `/series/new`, `/series/:id/edit` |
| Moderating readings and reviews | moderators, admins | `/admin/readings`, `/readings/:id` |
| The admin dashboard | admins | `/admin` |
| Users and roles | admins | `/admin/users`, `/admin/users/:id/edit` |
| The audit log | admins | `/admin/audit_logs` |

`/users/:id/password/edit` is Clearance's own route (the reset email links to it); `/passwords/:id/edit` is the app's. Both render the same form. `/` is My Shelf for a signed-in member and maps to the same pages as `/readings`; H4's normalizer has to resolve it through `recognize_path` like any other path.

## Settled in H3

- **Reset throttle wording.** "If the reset email doesn't arrive" stays vague ("a few tries in a short time"), so it doesn't go stale if the Rack::Attack limits change.
- **Row cap.** #301 kept the 3,000-row cap, so "How to import from Goodreads" keeps it.
- **Spelling.** The entries follow the app's US spelling ("catalog", "favorite").

# community_bookshelf help entries (draft)

Dec 20, 2026

The first help sections, pages and entries, rewritten from `doc/member-guide.md`, `moderator-guide.md` and `admin-guide.md` and checked against `config/routes.rb` and the views. Button and menu names match the app's labels. H3 turns this file into `db/help/*.yml`, which `bin/rails help:import` loads in every app of the family.

"Visible to" uses the help engine's roles: **everyone** includes signed-out visitors; **members** means any signed-in user (moderators and admins hold the member role too). Context paths use `:id` for ids. A path can map to more than one page.

## Getting started

### Signing up and signing in

Visible to: everyone. Context paths: `/sign_up`, `/users/new`, `/sign_in`, `/session/new`.

#### How to create an account

Choose **Sign Up** in the navigation bar, enter your email address and a password, then choose **Create Account**. Every new account is a member account, so you can start logging books straight away.

#### Confirming your email address

After you sign up, we send you a confirmation email. Confirming is optional: every feature works before you confirm. Until you do, **My Account** shows a reminder with a **Resend confirmation email** button, which you can use once a minute.

#### How to sign in and out

Choose **Sign In**, enter your email address and password, then choose **Sign In**. To sign out, open your account menu at the right of the navigation bar and choose **Sign Out**.

#### Do I need an account?

No, not to browse. Anyone can look through the books and series. You need to sign in to log readings, write reviews, keep lists or use the social features.

### Recovering your password

Visible to: everyone. Context paths: `/passwords/new`, `/users/:id/password/edit`, `/passwords/:id/edit`.

#### How to reset your password

On the sign-in page, choose **Forgot password?**, enter your email address and choose **Send Reset Link**. Open the link in the email, enter a new password and choose **Change Password**.

#### If the reset email doesn't arrive

Check your spam folder, and make sure you entered the address you signed up with. For security, the page looks the same whether or not an account exists for that address. After a few tries in a short time you'll need to wait a few minutes before you can ask again.

## Books

### Browsing books

Visible to: everyone. Context paths: `/books`, `/books/:id`.

#### How to find a book

**Books** lists the whole catalog, 20 at a time. Search by title or author, and sort by title, author, recently added or publication date. To filter, choose a tag in one of the **Browse by** rows.

#### Genre, mood and pace tags

Books carry three kinds of tag: genre (such as "fantasy"), mood (such as "dark") and pace (such as "fast-paced"). Choose a tag on a book's page or in the catalog to see every book that has it.

#### What a book page shows

A book page shows the cover, author, ISBN, page count, publish date, series, description, subjects and tags. It also shows **Similar Books**, which share the most tags with it. If you're signed in, it also shows **Your Readings of This Book**.

#### Community Readings

The **Community Readings** table on a book page shows what every member has logged for it: reader, status, rating, format and review. A private review shows as "Review is private". If you're signed in, choose a review to open it, where you can like it or comment on it.

### Series

Visible to: everyone. Context paths: `/series`, `/series/:id`.

#### How series work

**Series** lists every book series. A series page lists its books in reading order, and a book's page names its series and its place in that order.

### Adding a book

Visible to: members. Context paths: `/books/new`, `/book_search`.

#### How to add a book to the catalog

Search **Books** first to check it isn't already there. If it isn't, choose **Add a Book** and type the title or author under **Search for a Book**. Pick the right result, and the title, author, cover and description fill in from Open Library. Add genre, mood and pace tags (comma-separated), then save.

#### If the search doesn't find your book

Try fewer words, such as the title only or the author's surname. Books come from Open Library's search, so a book it doesn't list can't be added yet.

#### Who can change a book

Any member can add a book, but only moderators and admins can edit or delete one, including one you added. If a book's details are wrong, ask a moderator.

## Your reading

### My Shelf

Visible to: members. Context paths: `/readings`, `/readings/new`, `/readings/:id`, `/readings/:id/edit`.

#### How to log a book

On a book's page, choose **Add to Shelf**, or choose **Log a Reading** on My Shelf. Pick a status and, if you like, a rating, review, dates, progress and format, then save.

#### Reading statuses

Each reading has one status: Want to Read, Reading, Finished or DNF (did not finish). Change it as you go, for example from Reading to Finished when you reach the end.

#### Re-reading a book

Each reading of a book is a separate record with its own status, rating and review. On a book you've already logged, choose **Log a Re-read**. On My Shelf, a finished book also has **Start a re-read**, which adds a new Want to Read reading in one click.

#### Finding books on your shelf

Search My Shelf by title or author, filter it by status, rating or genre tag, and sort it by recently updated, title or rating. **Clear** removes every filter.

#### Recommended for You

Once you've finished a book or rated one 4 or 5 stars, My Shelf suggests books that share tags with it and aren't on your shelf yet.

#### Editing or deleting a reading

Open the reading to edit or delete it. Deleting hides the reading from your shelf and from everyone else, along with its likes and comments. Moderators can still see a deleted reading.

### Reviews and privacy

Visible to: members. Context paths: `/readings/:id`, `/readings/:id/edit`.

#### Who can see your review

Reviews are public by default. Uncheck **Visible to other members** on a reading to make its review private: then only you and moderators can read it, and other members see "Review is private". Only public reviews appear on your profile and in your followers' feeds.

#### Likes and comments

Any member can like or comment on a public review. You can delete your own comments, and moderators can delete any comment.

### Lists

Visible to: members. Context paths: `/shelves`, `/shelves/new`, `/shelves/:id`.

#### What lists are for

Lists let you group books however you like, such as "Beach Reads" or "To Buy", separately from your reading log. They're private: no one else can see them, not even moderators or admins.

#### How to add a book to a list

On a book's page, open **Save to a List** and choose a list. A list that already holds the book shows a check mark; choose it again to remove the book. **New List** in the same menu creates a list. **My Lists** shows all of them.

### Importing and exporting

Visible to: members. Context paths: `/readings`, `/goodreads_import/new`.

#### How to export your shelf

On My Shelf, choose **Export CSV** to download every reading you've logged: book, status, rating, format, dates, progress and review. A cell that starts with `=`, `+`, `-` or `@` gets a leading apostrophe, so a spreadsheet shows it as text rather than running it as a formula.

#### How to import from Goodreads

In Goodreads, go to My Books, then Import and export, then Export Library. On My Shelf, choose **Import from Goodreads** and upload that file (up to 5MB and 3,000 rows). Each row is matched to a catalog book by ISBN, or by title and author, and new books are added. Each row becomes a reading with the Goodreads shelf as its status, plus its rating, review and date read.

#### What the import skips

Books already on your shelf are skipped, so uploading the same file twice is safe. A row that can't be read is skipped and the rest still import; the result message says how many rows were skipped. Imported books don't show in your followers' feeds, so a big import doesn't flood them.

## Social

### Profiles and following

Visible to: members. Context paths: `/users/:id`, `/users/:id/followers`, `/users/:id/following`, `/feed`.

#### Profiles

Every member has a profile with their avatar, bio, favorite genres, reading counts, streak, badges, this year's challenge and recent public reviews. Choose a member's name anywhere in the app to open theirs, or choose **My Profile** in your account menu.

#### Following and the feed

Choose **Follow** on a member's profile. **Feed** then shows when they add, start, finish or publicly review a book. The feed stays empty until you follow someone.

### Buddy reads

Visible to: members. Context paths: `/buddy_reads`, `/buddy_reads/new`, `/buddy_reads/:id`.

#### How buddy reads work

A buddy read pairs you with one other member to read a book together. Invite them, and once they choose **Accept**, you share a private discussion that only the two of you can see. Each of you still logs the book on your own shelf.

#### Ending a buddy read

Either of you can choose **Cancel** while an invite is pending or once it's accepted, and either of you can choose **Mark Completed** once it's accepted. A declined or cancelled buddy read stops accepting new messages.

### Book clubs

Visible to: members. Context paths: `/clubs`, `/clubs/new`, `/clubs/:id`, `/clubs/:id/edit`.

#### How clubs work

A club is an open discussion group about one book. Any member can read a club's posts; choose **Join Club** to post. Starting a club joins you to it. Only the club's creator and moderators can edit or delete it.

#### Spoilers

Mark a post as a spoiler and it stays hidden from each member until they log the club's book as Finished. You and moderators always see it.

### Notifications

Visible to: members. Context path: `/notifications`.

#### What you're notified about

You get a notification when someone follows you, comments on your review, posts in a club you belong to, invites you to a buddy read or sends a buddy-read message. The bell in the navigation bar shows how many you haven't read.

#### Reading and clearing notifications

Choose a notification to mark it read and go to what it's about. **Mark all as read** clears them all, and **View all notifications** opens the full list. The bell updates when you load a new page.

#### The daily digest email

If you have notifications that haven't been emailed yet, you get one digest email a day listing them. Each notification is emailed only once, whether or not you've read it in the app.

## Goals and stats

### Challenges, streaks and badges

Visible to: members. Context paths: `/reading_challenges`, `/reading_challenges/new`, `/reading_challenges/:id/edit`.

#### Reading challenges

Set a goal of how many books to finish in a year, one challenge per year, and change it whenever you like. A book counts when you mark it Finished with a finish date in that year. Progress shows on **Reading Challenges**, your account page and your profile.

#### Reading streaks

Your streak counts the books you've finished in a row with no more than 30 days between finishes. If your last finish was more than 30 days ago, the streak starts again from zero.

#### Badges

Badges are awarded automatically for finishing books, writing reviews, building a streak and completing a challenge, in several tiers each. Once earned, a badge is yours for good. Your account page and your profile show the badges you've earned.

### My Stats

Visible to: members. Context path: `/stats`.

#### What My Stats shows

**My Stats** charts your finished books. **Genre Breakdown** counts their genre tags, **Reading Pace** shows books finished per month and **Pages Read Over Time** shows pages per month, the last two over the past 12 months. A chart shows a prompt instead until you have the data it needs, such as a finished book with a finish date.

## Your account

### Account settings

Visible to: members. Context path: `/account/edit`.

#### Your name, bio and avatar

Open **My Account** from your account menu. Your display name replaces your email address wherever others see your activity; leave it blank to show your email. An avatar can be a PNG, JPEG or WEBP image up to 5MB.

#### Favorite genres

Enter favorite genres as a comma-separated list, like the genre tags on a book. They appear on your profile.

#### Deleting your account

**Delete my account**, at the bottom of My Account, permanently deletes your readings, reviews, lists and everything else that's yours, after you re-enter your password. Books you added and clubs you started stay, credited to "Deleted user". This can't be undone. If you're the only admin, make someone else an admin first.

### API tokens

Visible to: members. Context paths: `/api_tokens`, `/api_tokens/new`.

#### What API tokens are for

An API token lets a script read or change your books and readings through the API, with the same permissions you have on the website. See the API Guide for how to use one.

#### How to create and revoke a token

On My Account, choose **Manage** next to API Access, then create a token with a name, the scopes it needs and an expiry. The token is shown only once, so copy it straight away. Choose **Revoke** to stop a token working.

## Moderating

### Editing and deleting books

Visible to: moderators and admins. Context paths: `/books/:id`, `/books/:id/edit`.

#### How to correct a book

Open the book, choose **Edit**, fix the details, tags or series and save. The change shows for everyone straight away.

#### How to delete a book

Open the book, choose **Delete** and confirm. Deleting is permanent: it also removes every member's readings, reviews, buddy reads and clubs for that book, so correct a book by editing it wherever you can. Each deletion is recorded in the audit log.

### Managing series

Visible to: moderators and admins. Context paths: `/series/new`, `/series/:id/edit`.

#### How to create or change a series

On **Series**, choose **Add a Series**. Edit or delete it from its page. To put a book in a series, edit the book and set its series and position.

### Moderating readings and reviews

Visible to: moderators and admins. Context paths: `/admin/readings`, `/readings/:id`.

#### The Reviewed Readings queue

**Reviewed Readings**, in the Admin menu, lists every reading with a review, most recently updated first, including private and deleted ones. Open, edit or delete a reading from there. A deleted row stays in the list, marked "Deleted".

#### What moderators can see

You can read private reviews and open any reading, including deleted ones. You always see spoiler posts in clubs. Members' lists and buddy reads stay private, even from moderators.

#### Removing comments and posts

A delete control appears on every review comment and club post while you're signed in as a moderator. Deleting someone else's reading is recorded in the audit log.

## Administration

### The admin dashboard

Visible to: admins. Context path: `/admin`.

#### What the dashboard shows

**Dashboard**, in the Admin menu, shows the total users, books and readings, the five most-read books, and charts of new users, books added and readings logged per month over the past year.

### Users and roles

Visible to: admins. Context paths: `/admin/users`, `/admin/users/:id/edit`.

#### How to change a user's roles

Open **Users** in the Admin menu, choose **Edit Roles** for a user, tick the roles they should have and choose **Update Roles**. A user can hold several roles at once. Every signed-in user has member permissions whatever their roles, so removing every role leaves them a member.

#### What each role can do

Members log readings, add books and use the social features. Moderators can also edit and delete books, create, edit and delete series, and moderate readings, reviews, comments and posts. Admins can do all of that, open the dashboard and change roles.

#### Keeping at least one admin

The only admin can't remove their own admin role or delete their own account, because no one could reach the admin pages afterward. Make another user an admin first.

### The audit log

Visible to: admins. Context path: `/admin/audit_logs`.

#### What the audit log records

**Audit Log**, in the Admin menu, lists moderator and admin actions, newest first: role changes (with the user's email and their roles before and after), book deletions and deletions of other members' readings. Each entry shows when it happened and who did it.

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

## Open questions for H3

- **Sign-in throttle wording.** "Recovering your password" says a few quick tries make you wait. Rack::Attack allows 3 reset requests per email per 15 minutes; check whether the help should give the number.
- **Row cap.** "How to import from Goodreads" gives the 3,000-row cap from #301; drop it if that PR changes.
- **Spelling.** The entries follow the app's US spelling ("catalog", "favorite").

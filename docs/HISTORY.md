# History

Dated narrative of what changed and why. CLAUDE.md holds only current-state facts; checkpoints add entries here.

## 2026-12-30 — Navbar "More" overflow menu

- **Done:** the navbar's main links had grown wide enough to wrap at desktop widths. Links that don't fit now move into a More dropdown (`nav_overflow_controller.js`), modelled on Bootstrap 6's nav-overflow demo. New `e2e/navigation.spec.js` (two parity scenarios) and a `clickNavLink` helper, which `e2e/stats.spec.js` needed because a member's "My Stats" is in More at 1280px.
- **Decisions:**
  - Links render twice on the server (nav item + More item) and JS only toggles `hidden`, like `pagination_nav_controller`: no hrefs built in JS, and no-JS/mobile keep the full list.
  - Admin stays out of More, since a dropdown nested in a dropdown is awkward.
  - Once links overflow, the rest spread across the row (`space-between`) instead of leaving a gap narrower than the next link before the help icon.
- **Next:** port to bookshelf-islands (React island) and bookshelf-spa, including the e2e scenarios and the nav-link helper.

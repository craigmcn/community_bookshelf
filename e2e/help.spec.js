import { test, expect } from "@playwright/test";
import { signIn, users } from "./support/auth";

test.describe("Help", () => {
  test("member opens help for their shelf in a panel and picks another page", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/readings");

    await page.getByRole("link", { name: "Help for this page (2 pages)" }).click();
    const panel = page.getByRole("dialog", { name: "Help for this page" });
    await expect(panel.getByRole("heading", { level: 3, name: "My Shelf" })).toBeVisible();

    await panel.getByRole("link", { name: "Importing and exporting" }).click();
    await expect(panel.getByRole("heading", { level: 3, name: "Importing and exporting" })).toBeFocused();

    await panel.getByRole("link", { name: "Open this page in Help" }).click();
    await expect(page.getByRole("heading", { level: 1, name: "Importing and exporting" })).toBeVisible();

    // Back restores the shelf from Turbo's cache, which must not keep the panel open
    await page.goBack();
    await expect(page.getByRole("heading", { name: "My Shelf" })).toBeVisible();
    await expect(page.locator("#handbook-help-panel")).toBeHidden();
    await expect(page.locator(".offcanvas-backdrop")).toHaveCount(0);
  });

  test("member answers whether a help page was helpful from the panel", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/readings");

    await page.getByRole("link", { name: "Help for this page (2 pages)" }).click();
    const panel = page.getByRole("dialog", { name: "Help for this page" });
    await panel.getByRole("button", { name: "Yes" }).click();
    // The button clicked was replaced, so focus moves to its pressed successor
    await expect(panel.getByRole("button", { name: "Yes", pressed: true })).toBeFocused();
    await expect(panel.getByRole("status")).toContainText("Thanks for your feedback");

    // The answer can change, and stays with the page
    await panel.getByRole("button", { name: "No" }).click();
    await expect(panel.getByRole("button", { name: "No", pressed: true })).toBeVisible();
    await panel.getByRole("link", { name: "Open this page in Help" }).click();
    await expect(page.getByRole("button", { name: "No", pressed: true })).toBeVisible();
  });

  test("member leaving a page while its help panel opens doesn't get it back stuck open", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/readings");

    // Turbo snapshots the page as it leaves; here that happens mid-animation, while the panel is
    // still "showing" (Bootstrap adds "show" only once it has slid in)
    const snapshot = await page.evaluate(() => {
      document.querySelector("a[aria-label^='Help for this page']").click();
      const opening = document.querySelector("#handbook-help-panel").classList.contains("showing");
      document.dispatchEvent(new Event("turbo:before-cache"));
      return {
        opening,
        classes: [...document.querySelector("#handbook-help-panel").classList],
        backdrops: document.querySelectorAll(".offcanvas-backdrop").length,
        overflow: document.body.style.overflow,
      };
    });

    expect(snapshot.opening).toBe(true);
    expect(snapshot.classes).not.toContain("showing");
    expect(snapshot.classes).not.toContain("show");
    expect(snapshot.backdrops).toBe(0);
    expect(snapshot.overflow).toBe("");
    await expect(page.locator("#handbook-help-panel")).toBeHidden();
  });

  test("member searches help, finding member pages only once signed in", async ({ page }) => {
    await page.goto("/help");
    await page.getByRole("searchbox", { name: "Search help" }).fill("spoilers");
    await page.getByRole("button", { name: "Search" }).click();
    await expect(page.getByText("No help matches “spoilers”.")).toBeVisible();

    await signIn(page, users.member);
    await page.goto("/help");
    await page.getByRole("searchbox", { name: "Search help" }).fill("spoilers");
    await page.getByRole("button", { name: "Search" }).click();
    await expect(page.getByRole("heading", { level: 2, name: "Book clubs" })).toBeVisible();
    await expect(page.locator("mark").first()).toHaveText("spoiler", { ignoreCase: true });

    await page.getByRole("link", { name: "Spoilers", exact: true }).click();
    await expect(page.getByRole("heading", { level: 1, name: "Book clubs" })).toBeVisible();
    await expect(page).toHaveURL(/#entry-\d+$/);
  });

  test("help home lists only the sections the visitor's role may read", async ({ page }) => {
    await page.goto("/help");
    await expect(page.getByRole("heading", { level: 2, name: "Getting started" })).toBeVisible();
    await expect(page.getByRole("heading", { level: 2, name: "Books" })).toBeVisible();
    await expect(page.getByRole("heading", { level: 2, name: "Your reading" })).toHaveCount(0);
    await expect(page.getByRole("link", { name: "Adding a book" })).toHaveCount(0);

    // Scoped to its section, since a re-run can also list it under Most viewed
    await page.getByRole("region", { name: "Books" }).getByRole("link", { name: "Browsing books" }).click();
    await expect(page.getByRole("heading", { level: 1, name: "Browsing books" })).toBeVisible();
    await expect(page.getByRole("navigation", { name: "On this page" }).getByRole("link")).toHaveCount(4);

    await signIn(page, users.moderator);
    await page.goto("/help");
    await expect(page.getByRole("heading", { level: 2, name: "Your reading" })).toBeVisible();
    await expect(page.getByRole("heading", { level: 2, name: "Moderating" })).toBeVisible();
    await expect(page.getByRole("heading", { level: 2, name: "Administration" })).toHaveCount(0);
  });

  test("moderator gets moderating help alongside the catalog help on a book page", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/books");
    await page.getByRole("link", { name: "The Great Gatsby" }).click();
    await expect(page.getByRole("link", { name: "Help for this page (1 page)" })).toBeVisible();

    await page.context().clearCookies();
    await signIn(page, users.moderator);
    await page.goto("/books");
    await page.getByRole("link", { name: "The Great Gatsby" }).click();
    await page.getByRole("link", { name: "Help for this page (2 pages)" }).click();
    const panel = page.getByRole("dialog", { name: "Help for this page" });
    await expect(panel.getByRole("heading", { level: 3, name: "Browsing books" })).toBeVisible();
    await panel.getByRole("link", { name: "Editing and deleting books" }).click();
    await expect(panel.getByRole("heading", { level: 3, name: "Editing and deleting books" })).toBeFocused();
  });

  test("admin edits a help entry and readers see the change", async ({ page, browser }) => {
    await signIn(page, users.admin);
    await page.goto("/");
    await page.getByRole("link", { name: "Admin", exact: true }).click();
    await page.getByRole("link", { name: "Edit Help" }).click();
    await expect(page.getByRole("heading", { level: 1, name: "Edit help" })).toBeVisible();

    await page.getByRole("main").getByRole("link", { name: "Series", exact: true }).click();
    await page.getByRole("link", { name: /^Edit\s*: How series work$/ }).click();
    // Trix is loaded by the form's own head script, which Turbo runs on navigation
    const editor = page.locator("trix-editor");
    await expect(editor).toContainText("lists every book series");
    const editUrl = page.url();
    const original = await editor.evaluate((el) => el.value);
    let saved = false;
    try {
      await editor.click();
      // Trix's document always ends in a newline, so the text ends one before its length
      await editor.evaluate((el) => el.editor.setSelectedRange(el.editor.getDocument().getLength() - 1));
      await page.keyboard.type(" Ask a moderator to add one.");
      await page.getByRole("button", { name: "Update Entry" }).click();
      await expect(page.getByRole("link", { name: "Done editing" })).toBeVisible();
      saved = true;

      const reader = await browser.newPage();
      await reader.goto("/help");
      await reader.getByRole("region", { name: "Books" }).getByRole("link", { name: "Series", exact: true }).click();
      await expect(reader.getByText("its place in that order. Ask a moderator to add one.")).toBeVisible();
      await reader.close();
    } finally {
      // Restore the text (Trix rewrites the markup) even after a failure, so a re-run starts clean
      if (saved) {
        await page.goto(editUrl);
        await expect(editor).toContainText("Ask a moderator");
        await editor.evaluate((el, html) => el.editor.loadHTML(html), original);
        await page.getByRole("button", { name: "Update Entry" }).click();
      }
    }
    await expect(page.getByRole("link", { name: "Done editing" })).toBeVisible();
    await expect(page.getByText("Ask a moderator to add one.")).toHaveCount(0);
  });

  test("admin adds an app URL to a help page, and that app page offers it", async ({ page, baseURL }) => {
    await signIn(page, users.admin);
    await page.goto("/help/sections");
    await page.getByRole("link", { name: /^Edit\s*: My Stats$/ }).click();
    await expect(page.getByRole("heading", { level: 1, name: "Edit page" })).toBeVisible();
    const editUrl = page.url();
    const contexts = page.getByRole("region", { name: "Shown on these app pages" });
    try {
      await page.getByLabel("App URL").fill(`${baseURL}/feed`);
      await page.getByRole("button", { name: "Add" }).click();
      await expect(contexts.getByRole("button", { name: "Remove /feed" })).toBeVisible();

      await page.goto("/feed");
      await page.getByRole("link", { name: "Help for this page (2 pages)" }).click();
      const panel = page.getByRole("dialog", { name: "Help for this page" });
      await panel.getByRole("link", { name: "My Stats" }).click();
      await expect(panel.getByRole("heading", { level: 3, name: "My Stats" })).toBeFocused();
    } finally {
      // Removed even after a failure, so a re-run against the same database can add it again
      await page.goto(editUrl);
      if (await contexts.getByRole("button", { name: "Remove /feed" }).count()) {
        await contexts.getByRole("button", { name: "Remove /feed" }).click();
      }
    }
    await expect(contexts.getByRole("button", { name: "Remove /feed" })).toHaveCount(0);
    await page.goto("/feed");
    await expect(page.getByRole("link", { name: "Help for this page (1 page)" })).toBeVisible();
  });
});

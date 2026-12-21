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
});

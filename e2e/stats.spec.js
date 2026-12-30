import { test, expect } from "@playwright/test";
import { signIn, users } from "./support/auth";
import { clickNavLink } from "./support/navigation";

// Charts are drawn by script, so a Content Security Policy change can stop them silently (#306)
function trackCspErrors(page) {
  const errors = [];
  page.on("console", (message) => {
    if (message.type() === "error" && /Content Security Policy/.test(message.text())) errors.push(message.text());
  });
  return errors;
}

test.describe("Stats", () => {
  test("member's stats draw their charts once they finish a book", async ({ page }) => {
    const cspErrors = trackCspErrors(page);
    await signIn(page, users.member);

    // Its own finished reading, removed again below, so the charts have data
    await page.goto("/readings/new");
    await page.getByLabel("Book").selectOption({ label: "1984" });
    await page.getByLabel("Status").selectOption("finished");
    await page.getByLabel("Finished").fill(new Date().toISOString().slice(0, 10));
    await page.getByRole("button", { name: "Create Reading" }).click();
    await expect(page).toHaveURL(/\/readings\/\d+$/);
    const readingUrl = page.url();

    try {
      await clickNavLink(page, "My Stats");
      await expect(page.getByRole("heading", { level: 1, name: "My Stats" })).toBeVisible();
      for (const title of ["Genre Breakdown", "Reading Pace"]) {
        const card = page.locator(".card", { has: page.getByRole("heading", { name: title }) });
        await expect(card.locator("[data-controller=chart] canvas")).toBeVisible();
      }

      // Back restores Turbo's snapshot, whose canvases are blank copies: marked here, they must be redrawn
      const charts = page.locator("[data-controller=chart] canvas");
      await charts.evaluateAll((canvases) => canvases.forEach((canvas) => (canvas.dataset.stale = "1")));
      await clickNavLink(page, "My Shelf");
      await expect(page.getByRole("heading", { name: "My Shelf" })).toBeVisible();
      await page.goBack();
      await expect(charts).toHaveCount(2);
      await expect(page.locator("[data-controller=chart] canvas[data-stale]")).toHaveCount(0);
    } finally {
      await page.goto(readingUrl);
      page.once("dialog", (dialog) => dialog.accept());
      await page.getByRole("button", { name: "Delete" }).click();
      await expect(page.getByRole("alert")).toContainText("Reading was removed.");
    }
    expect(cspErrors).toEqual([]);
  });

  test("admin dashboard draws its trend charts", async ({ page }) => {
    const cspErrors = trackCspErrors(page);
    await signIn(page, users.admin);
    await page.goto("/admin");

    await expect(page.locator("[data-controller=chart] canvas")).toHaveCount(3);
    expect(cspErrors).toEqual([]);
  });
});

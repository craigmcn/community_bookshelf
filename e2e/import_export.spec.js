import { readFile } from "node:fs/promises";
import { test, expect } from "./support/fixtures";
import { signIn, submitSignInForm, users } from "./support/auth";

test.describe("Shelf import and export", () => {
  // each needs a real browser: Turbo has to leave the .csv link alone and submit the multipart form
  test("member can download their shelf as CSV", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/readings");

    const downloading = page.waitForEvent("download");
    await page.getByRole("link", { name: "Export CSV" }).click();
    const download = await downloading;

    expect(download.suggestedFilename()).toMatch(/^my-shelf-\d{4}-\d{2}-\d{2}\.csv$/);
    expect(await readFile(await download.path(), "utf8")).toContain("The Great Gatsby,F. Scott Fitzgerald");
  });

  test("My Shelf fits a 320px phone without sideways scrolling", async ({ page }) => {
    await page.setViewportSize({ width: 320, height: 640 });
    await signIn(page, users.member);
    await page.goto("/readings");

    await expect(page.getByRole("link", { name: "Log a Reading" })).toBeInViewport({ ratio: 1 });
    expect(await page.evaluate(() => document.documentElement.scrollWidth)).toBeLessThanOrEqual(320);
  });

  test("member can upload a Goodreads CSV, skipping books already on their shelf", async ({ page }) => {
    await signIn(page, users.member);
    await page.goto("/readings");
    await page.getByRole("link", { name: "Import from Goodreads" }).click();

    // only an already-shelved book, so the import adds nothing and there's nothing to revert
    await page.getByLabel("Goodreads CSV export").setInputFiles({
      name: "goodreads.csv",
      mimeType: "text/csv",
      buffer: Buffer.from("Title,Author,Exclusive Shelf\nThe Great Gatsby,F. Scott Fitzgerald,read\n"),
    });
    await page.getByRole("button", { name: "Import" }).click();

    await expect(page).toHaveURL(/\/readings$/);
    await expect(page.getByText("Imported 0 book(s). Skipped 1 row(s)")).toBeVisible();
  });

  test("signing in after a signed-out Export CSV visit lands on a page instead of stalling", async ({ page }) => {
    // Turbo fetches the post-sign-in redirect and drops a CSV response, leaving the form on screen
    await page.goto("/readings/export.csv");
    await expect(page).toHaveURL(/\/sign_in$/);
    await submitSignInForm(page, users.member);

    await expect(page).toHaveURL(/\/$/);
  });
});

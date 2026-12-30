import { test, expect } from "@playwright/test";
import { signIn, users } from "./support/auth";

test.describe("Navigation", () => {
  test("links that don't fit the navbar move into a More menu", async ({ page }) => {
    await page.setViewportSize({ width: 1000, height: 800 });
    await signIn(page, users.admin);
    const navbar = page.getByRole("navigation").first();

    await expect(navbar.getByRole("link", { name: "Books", exact: true })).toBeVisible();
    await expect(navbar.getByRole("link", { name: "My Stats" })).toBeHidden();
    await navbar.getByRole("button", { name: "More" }).click();
    await navbar.getByRole("link", { name: "My Stats" }).click();
    await expect(page.getByRole("heading", { level: 1, name: "My Stats" })).toBeVisible();

    // Widening the window brings links back out of the menu
    const hiddenCount = () => navbar.locator("[data-nav-overflow-target=item][hidden]").count();
    const narrowHidden = await hiddenCount();
    await page.setViewportSize({ width: 1400, height: 800 });
    await expect.poll(hiddenCount).toBeLessThan(narrowHidden);
    await expect(navbar.getByRole("link", { name: "Books", exact: true })).toBeVisible();
  });

  test("a long display name doesn't push the navbar off the page", async ({ page }) => {
    const errors = [];
    page.on("pageerror", (error) => errors.push(error.message));
    await page.setViewportSize({ width: 1000, height: 800 });
    await signIn(page, users.admin);
    await page.goto("/account/edit");
    await page.getByLabel("Display Name").fill("A".repeat(100));
    await page.getByRole("button", { name: "Save Changes" }).click();
    await expect(page.getByRole("alert")).toContainText("Profile updated");

    try {
      const pageWidth = await page.evaluate(() => document.documentElement.scrollWidth);
      expect(pageWidth).toBeLessThanOrEqual(1000);
      await expect(page.getByRole("navigation").first().getByRole("link", { name: "A".repeat(100) })).toBeInViewport({ ratio: 1 });
      expect(errors).toEqual([]);
    } finally {
      // revert so the fixture user stays stable for other specs/runs
      await page.goto("/account/edit");
      await page.getByLabel("Display Name").fill("");
      await page.getByRole("button", { name: "Save Changes" }).click();
      await expect(page.getByRole("alert")).toContainText("Profile updated");
    }
  });

  test("the collapsed mobile menu lists every link without a More menu", async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await signIn(page, users.admin);
    const navbar = page.getByRole("navigation").first();

    await navbar.getByRole("button", { name: "Toggle navigation" }).click();
    await expect(navbar.getByRole("link", { name: "My Stats" })).toBeVisible();
    await expect(navbar.getByRole("button", { name: "More" })).toBeHidden();
  });
});

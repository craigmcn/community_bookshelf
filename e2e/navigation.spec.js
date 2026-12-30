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

  test("the collapsed mobile menu lists every link without a More menu", async ({ page }) => {
    await page.setViewportSize({ width: 390, height: 844 });
    await signIn(page, users.admin);
    const navbar = page.getByRole("navigation").first();

    await navbar.getByRole("button", { name: "Toggle navigation" }).click();
    await expect(navbar.getByRole("link", { name: "My Stats" })).toBeVisible();
    await expect(navbar.getByRole("button", { name: "More" })).toBeHidden();
  });
});

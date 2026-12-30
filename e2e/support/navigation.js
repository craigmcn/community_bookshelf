// Links that don't fit the navbar sit in its More menu, which depends on the
// viewport and the signed-in user's name, so specs follow a nav link through this
export async function clickNavLink(page, name) {
  // The controller sorts links into More as it connects, so wait for it before checking
  await page.waitForFunction(() => {
    const list = document.querySelector("[data-controller~=nav-overflow]");
    return list && window.Stimulus?.getControllerForElementAndIdentifier(list, "nav-overflow");
  });
  const navbar = page.getByRole("navigation").first();
  const link = navbar.getByRole("link", { name, exact: true });
  if (!(await link.isVisible())) await navbar.getByRole("button", { name: "More" }).click();
  await link.click();
}

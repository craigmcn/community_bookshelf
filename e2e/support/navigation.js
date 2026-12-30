// Links that don't fit the navbar sit in its More menu, which depends on the
// viewport and the signed-in user's name, so specs follow a nav link through this
export async function clickNavLink(page, name) {
  const navbar = page.getByRole("navigation").first();
  const link = navbar.getByRole("link", { name, exact: true });
  if (!(await link.isVisible())) await navbar.getByRole("button", { name: "More" }).click();
  await link.click();
}

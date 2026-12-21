require "test_helper"

# help_link_for_current_page and help_panel_for_current_page, as a host page (the dummy's
# BooksController) renders them
class Handbook::HelpLinkTest < ActionDispatch::IntegrationTest
  setup do
    handbook_pages(:signing_in).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    handbook_pages(:shelf).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
  end

  test "a page with help gets a link that opens the panel, which lists the pages" do
    get "/books/12", headers: {"X-Test-User" => "member"}

    first = handbook_pages(:signing_in)
    assert_select "a[data-bs-toggle='offcanvas'][data-bs-target='#handbook-help-panel'][href='#{handbook.page_path(first)}']" \
      "[aria-label='Help for this page (2 pages)'][data-turbo-prefetch='false']", "Help"
    assert_select "#handbook-help-panel.offcanvas[data-controller='handbook-panel']" \
      "[data-handbook-panel-src-value='#{handbook.panel_page_path(first)}']" do
      assert_select "a.nav-link.active[aria-current='true'][data-turbo-frame='handbook_panel_page']", first.title
      assert_select "a.nav-link[href='#{handbook.panel_page_path(handbook_pages(:shelf))}']", "My Shelf"
      assert_select "turbo-frame#handbook_panel_page[target='_top']"
      assert_select "a[href='#{handbook.root_path}']", "All help"
    end
  end

  test "the panel offers only what the visitor may read, without a list for one page" do
    get "/books/12"

    assert_select "a[aria-label='Help for this page (1 page)']"
    assert_select "#handbook-help-panel nav", count: 0
    assert_select "#handbook-help-panel", text: /My Shelf/, count: 0
  end

  test "a page without help gets a plain link to all help, and no panel" do
    get "/books/new"

    assert_select "a[data-bs-toggle]", count: 0
    assert_select "a[href='#{handbook.root_path}']", "Help"
    assert_select "#handbook-help-panel", count: 0
  end
end

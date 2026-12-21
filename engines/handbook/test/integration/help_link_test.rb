require "test_helper"

# help_link_for_current_page, as a host page (the dummy's BooksController) renders it
class Handbook::HelpLinkTest < ActionDispatch::IntegrationTest
  setup do
    handbook_pages(:signing_in).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    handbook_pages(:shelf).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
  end

  test "a page with help gets a menu of it, then a link to all help" do
    get "/books/12", headers: {"X-Test-User" => "member"}

    assert_select "li.dropdown a.dropdown-toggle[aria-label='Help for this page (2 pages)']", "Help"
    assert_select ".dropdown-menu a", text: handbook_pages(:signing_in).title
    assert_select ".dropdown-menu a[href='#{handbook.root_path}']", "All help"
  end

  test "the menu lists only what the visitor may read" do
    get "/books/12"

    assert_select "a.dropdown-toggle[aria-label='Help for this page (1 page)']"
    assert_select ".dropdown-menu a", text: "My Shelf", count: 0
  end

  test "a page without help gets a plain link to all help" do
    get "/books/new"

    assert_select "li.dropdown", count: 0
    assert_select "a[href='#{handbook.root_path}']", "Help"
  end
end

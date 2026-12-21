require "test_helper"

# pages#show: public, role-filtered, with an edit mode for editors
class Handbook::PageReadingTest < ActionDispatch::IntegrationTest
  setup do
    @page = handbook_pages(:signing_in)
    handbook_entries(:sign_in).update!(body: "<p>Choose <strong>Sign In</strong>.</p>")
  end

  test "a signed-out visitor reads a public page, with an anchor per entry" do
    get handbook.page_path(@page)

    assert_response :success
    assert_select "h1", @page.title
    entry = handbook_entries(:sign_in)
    assert_select "section##{entry.anchor} h2", entry.title
    assert_select "section##{entry.anchor} strong", "Sign In"
    assert_select "nav[aria-label='On this page'] a[href='##{entry.anchor}']", entry.title
    assert_select "a", text: "Edit mode", count: 0
  end

  test "the slug in the URL doesn't have to match the title" do
    get handbook.page_path("#{@page.id}-an-old-title")

    assert_response :success
  end

  test "a page the visitor's roles don't cover is not found, signed out or in" do
    get handbook.page_path(handbook_pages(:shelf))
    assert_response :not_found

    get handbook.page_path(handbook_pages(:shelf)), headers: {"X-Test-User" => "moderator"}
    assert_response :not_found

    get handbook.page_path(handbook_pages(:shelf)), headers: {"X-Test-User" => "member"}
    assert_response :success
  end

  test "a public page in a restricted section is not found for someone outside it" do
    get handbook.page_path(handbook_pages(:editing_books)), headers: {"X-Test-User" => "member"}

    assert_response :not_found
  end

  test "edit mode is only for editors, and adds the edit links" do
    get handbook.page_path(@page, edit: 1), headers: {"X-Test-User" => "moderator"}
    assert_select "a[href='#{handbook.edit_entry_path(handbook_entries(:sign_in))}']", count: 0

    get handbook.page_path(@page), headers: {"X-Test-User" => "admin"}
    assert_select "a[href=?]", handbook.page_path(@page, edit: 1), text: "Edit mode"
    assert_select "a[href='#{handbook.edit_entry_path(handbook_entries(:sign_in))}']", count: 0

    get handbook.page_path(@page, edit: 1), headers: {"X-Test-User" => "admin"}
    assert_select "a[href='#{handbook.edit_entry_path(handbook_entries(:sign_in))}']"
    assert_select "a[href='#{handbook.new_page_entry_path(@page)}']", "Add an Entry"
    assert_select "a[href='#{handbook.page_path(@page)}']", "Done editing"
  end

  test "an editor can read a restricted page" do
    get handbook.page_path(handbook_pages(:editing_books)), headers: {"X-Test-User" => "admin"}

    assert_response :success
  end

  test "the JSON has the page, its section and each entry's rendered body" do
    get handbook.page_path(@page, format: :json)

    body = response.parsed_body
    assert_equal [@page.id, @page.title, false], body.values_at("id", "title", "can_edit")
    assert_equal "Getting started", body.dig("section", "title")
    assert_equal ["How to create an account", "How to sign in and out"], body["entries"].pluck("title")
    entry = body["entries"].last
    assert_equal "entry-#{handbook_entries(:sign_in).id}", entry["anchor"]
    assert_includes entry["body_html"], "<strong>Sign In</strong>"
    assert_equal "", body["entries"].first["body_html"]
  end

  test "the JSON for a hidden page is a 404 too" do
    get handbook.page_path(handbook_pages(:shelf), format: :json)

    assert_response :not_found
  end

  test "a missing or hidden page tells a signed-out visitor they may need to sign in" do
    saved = Handbook.config
    Handbook.config = saved.dup.tap { it.sign_in_path = "/sign_in" }

    [handbook.page_path(handbook_pages(:shelf)), handbook.page_path(0)].each do |path|
      get path
      assert_response :not_found
      assert_select "a[href='/sign_in']", "Sign in"
    end

    get handbook.page_path(0), headers: {"X-Test-User" => "member"}
    assert_select "a[href='/sign_in']", count: 0
  ensure
    Handbook.config = saved
  end

  test "edit mode shows both the section's and the page's roles, since a reader needs one of each" do
    page = handbook_pages(:editing_books)
    page.update!(roles: %w[member])

    get handbook.page_path(page, edit: 1), headers: {"X-Test-User" => "admin"}
    assert_select ".badge", "Section: Moderator or Admin"
    assert_select ".badge", "Page: Member"

    get handbook.page_path(@page, edit: 1), headers: {"X-Test-User" => "admin"}
    assert_select "p", text: /Visible to:\s+Everyone/
  end

  test "the panel serves a page's entries in its Turbo Frame, without the layout" do
    get handbook.panel_page_path(@page), headers: {"Turbo-Frame" => "handbook_panel_page"}

    assert_response :success
    assert_no_match(/<html/, response.body)
    assert_select "turbo-frame#handbook_panel_page[target='_top']" do
      assert_select "h3", @page.title
      assert_select "h4", handbook_entries(:sign_in).title
      assert_select "strong", "Sign In"
      assert_select "a[href='#{handbook.page_path(@page)}']", "Open this page in Help"
    end
  end

  test "the panel opened outside a frame is the page, and a hidden page is not found" do
    get handbook.panel_page_path(@page)
    assert_redirected_to handbook.page_path(@page)

    get handbook.panel_page_path(handbook_pages(:shelf)), headers: {"Turbo-Frame" => "handbook_panel_page"}
    assert_response :not_found
    assert_select "turbo-frame#handbook_panel_page", /isn't available/
    assert_no_match(/My Shelf/, response.body)
    get handbook.panel_page_path(handbook_pages(:shelf)), headers: {"Turbo-Frame" => "handbook_panel_page", "X-Test-User" => "member"}
    assert_response :success
  end
end

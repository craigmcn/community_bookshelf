require "test_helper"

class Handbook::HomeControllerTest < ActionDispatch::IntegrationTest
  test "a signed-out visitor sees only public sections and pages" do
    get handbook.root_path

    assert_response :success
    assert_select "h2", text: "Getting started"
    assert_select "a", text: "Signing up and signing in"
    assert_select "a", text: "My Shelf", count: 0
    assert_select "h2", text: "Moderating", count: 0
    assert_select "a", text: "Edit help", count: 0
  end

  test "a member also sees member pages, but not a restricted section" do
    get handbook.root_path, headers: {"X-Test-User" => "member"}

    assert_select "a", text: "My Shelf"
    assert_select "h2", text: "Moderating", count: 0
  end

  test "a section's roles gate its pages even when the page lists none" do
    get handbook.root_path, headers: {"X-Test-User" => "moderator"}

    assert_select "a", text: "Editing and deleting books"
    assert_select "a", text: "My Shelf", count: 0
  end

  test "an editor sees everything and a link to the outline" do
    get handbook.root_path, headers: {"X-Test-User" => "admin"}

    assert_select "a", text: "My Shelf"
    assert_select "a", text: "Editing and deleting books"
    assert_select "a[href='#{handbook.sections_path}']", "Edit help"
  end

  test "the JSON lists the visible sections and pages in order" do
    get handbook.root_path(format: :json), headers: {"X-Test-User" => "member"}

    body = response.parsed_body
    assert_equal false, body["can_edit"]
    assert_equal ["Getting started"], body["sections"].pluck("title")
    pages = body["sections"].first["pages"]
    assert_equal ["Signing up and signing in", "Recovering your password", "My Shelf"], pages.pluck("title")
    assert_equal handbook.page_path(handbook_pages(:signing_in)), pages.first["path"]
  end

  test "the most viewed and most helpful lists hold only pages the visitor may read" do
    handbook_pages(:passwords).update_columns(views_count: 5, helpful_count: 1)
    handbook_pages(:signing_in).update_columns(views_count: 9, helpful_count: 30, unhelpful_count: 2)
    handbook_pages(:shelf).update_columns(views_count: 50, helpful_count: 80)

    get handbook.root_path
    assert_select "section[aria-labelledby='handbook-most-viewed'] li", count: 2
    assert_select "section[aria-labelledby='handbook-most-viewed'] li:first-child a", "Signing up and signing in"
    assert_select "section[aria-labelledby='handbook-most-helpful'] li:first-child a", "Signing up and signing in"
    assert_select "a", text: "My Shelf", count: 0

    get handbook.root_path, headers: {"X-Test-User" => "member", "Accept" => "application/json"}
    assert_equal ["My Shelf", "Signing up and signing in", "Recovering your password"],
      response.parsed_body["most_viewed"].pluck("title")
    assert_equal "My Shelf", response.parsed_body["most_helpful"].first["title"]
  end

  test "no lists until pages have views or votes" do
    get handbook.root_path

    assert_select "#handbook-most-viewed", count: 0
    assert_select "#handbook-most-helpful", count: 0
  end
end

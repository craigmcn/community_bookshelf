require "test_helper"

class Handbook::SearchesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @reset = Handbook::Entry.create!(page: handbook_pages(:passwords), title: "Resetting your password",
      body: "<p>Choose Forgot password on the sign-in page.</p>")
    # Text that looks like markup, as an entry about HTML might hold, must come out escaped
    @reset.update_column(:search_text, "Choose Forgot password on the sign-in page. <b>bold</b>")
    @shelf = Handbook::Entry.create!(page: handbook_pages(:shelf), title: "Filtering your shelf",
      body: "<p>Your password is never shown here.</p>")
    @delete = Handbook::Entry.create!(page: handbook_pages(:editing_books), title: "Deleting a book",
      body: "<p>Moderators delete a book with the password-protected button.</p>")
  end

  test "a signed-out visitor finds only public pages, with entry links and marked snippets" do
    get handbook.search_path(q: "password")

    assert_response :success
    assert_select "input[type=search][name=q][value=password]"
    assert_select "h2 a[href='#{handbook.page_path(handbook_pages(:passwords))}']", "Recovering your password"
    assert_select "a[href='#{handbook.page_path(handbook_pages(:passwords), anchor: @reset.anchor)}']", "Resetting your password"
    assert_select "mark", text: "password"
    assert_select "b", count: 0
    assert_includes response.body, "&lt;b&gt;bold&lt;/b&gt;"
    assert_select "a", text: "My Shelf", count: 0
    assert_select "a", text: "Editing and deleting books", count: 0
  end

  test "members and moderators find the pages their roles allow" do
    get handbook.search_path(q: "password"), headers: {"X-Test-User" => "member"}
    assert_select "h2 a", text: "My Shelf"
    assert_select "h2 a", text: "Editing and deleting books", count: 0

    get handbook.search_path(q: "password"), headers: {"X-Test-User" => "moderator"}
    assert_select "h2 a", text: "Editing and deleting books"
    assert_select "h2 a", text: "My Shelf", count: 0
  end

  test "editors find every page" do
    get handbook.search_path(q: "password"), headers: {"X-Test-User" => "admin"}

    assert_select "h2 a", 3
  end

  test "no match, an excluded-only query and no query each say so" do
    get handbook.search_path(q: "zebra")
    assert_select "p", text: /No help matches “zebra”/

    get handbook.search_path(q: "-password")
    assert_select "p", text: /Search for a word or phrase/

    get handbook.search_path
    assert_response :success
    assert_select "h2", count: 0
    assert_select "p", text: /No help matches/, count: 0
  end

  test "the query shown is the part that was searched" do
    get handbook.search_path(q: "zebra#{"z" * 400}", format: :json)

    assert_equal Handbook::QueryParser::MAX_LENGTH, response.parsed_body["query"].length
  end

  test "a q that isn't a string is no query" do
    get handbook.search_path(q: {a: "password"})

    assert_response :success
    assert_select "h2", count: 0
  end

  test "JSON gives the results with plain and marked snippets" do
    get handbook.search_path(q: "+forgot password", format: :json), headers: {"X-Test-User" => "member"}

    assert_response :success
    body = response.parsed_body
    assert_equal "+forgot password", body["query"]
    assert_equal 1, body["results"].size
    result = body["results"].first
    assert_equal({"id" => handbook_pages(:passwords).id, "title" => "Recovering your password",
                  "section" => "Getting started", "path" => handbook.page_path(handbook_pages(:passwords))},
      result.except("entries"))
    entry = result["entries"].sole
    assert_equal @reset.id, entry["id"]
    assert_equal handbook.page_path(handbook_pages(:passwords), anchor: @reset.anchor), entry["path"]
    assert_equal "Choose Forgot password on the sign-in page. <b>bold</b>", entry["snippet"]
    assert_includes entry["snippet_html"], "<mark>Forgot</mark> <mark>password</mark>"
    assert_includes entry["snippet_html"], "&lt;b&gt;bold&lt;/b&gt;"
  end

  test "JSON with no query gives no results" do
    get handbook.search_path(format: :json)

    assert_response :success
    assert_equal({"query" => "", "results" => []}, response.parsed_body)
  end

  test "the help home has a search box" do
    get handbook.root_path

    assert_select "form[action='#{handbook.search_path}'][method=get] input[type=search][name=q]"
  end
end

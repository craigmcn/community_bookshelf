require "test_helper"

# Every help JSON response here is checked against doc/openapi.yaml by OpenapiContract's hook
# (#311), so these tests mostly need to reach each documented status.
class HelpJsonContractTest < ActionDispatch::IntegrationTest
  JSON_HEADERS = {"Accept" => "application/json"}.freeze

  setup do
    section = Handbook::Section.create!(title: "Getting started")
    @page = section.pages.create!(title: "Signing in")
    @page.entries.create!(title: "How to sign in", body: "<p>Choose <strong>Sign In</strong> in the navbar.</p>")
    @page.contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    @member_page = section.pages.create!(title: "My Shelf", roles: %w[member])
  end

  test "the help home and a page, signed out and signed in" do
    get handbook.root_path, headers: JSON_HEADERS
    assert_response :success
    assert_equal false, response.parsed_body["can_edit"]

    get handbook.page_path(@page), headers: JSON_HEADERS
    assert_response :success
    assert_nil response.parsed_body["vote"]
    assert response.parsed_body["csrf_token"].present?

    sign_in_as users(:member)
    get handbook.page_path(@member_page, format: :json)
    assert_response :success
  end

  test "a page the visitor can't read is a 404" do
    get handbook.page_path(@member_page), headers: JSON_HEADERS

    assert_response :not_found
  end

  test "context lookups, and one without a url" do
    get handbook.context_lookup_path(url: "/books/1"), headers: JSON_HEADERS
    assert_equal [@page.id], response.parsed_body["pages"].pluck("id")

    get handbook.context_lookup_path, headers: JSON_HEADERS
    assert_response :bad_request
  end

  test "search results with snippets" do
    get handbook.search_path(q: "navbar"), headers: JSON_HEADERS

    assert_response :success
    entry = response.parsed_body["results"].sole["entries"].sole
    assert_includes entry["snippet_html"], "<mark>navbar</mark>"
  end

  test "votes, a bad answer and a page the visitor can't read" do
    post handbook.page_votes_path(@page), params: {helpful: true}, as: :json
    assert_response :created
    get handbook.page_path(@page), headers: JSON_HEADERS
    assert_equal true, response.parsed_body["vote"]

    post handbook.page_votes_path(@page), params: {helpful: "maybe"}, as: :json
    assert_response :bad_request

    post handbook.page_votes_path(@member_page), params: {helpful: true}, as: :json
    assert_response :not_found
  end

  test "a NUL byte in a help JSON request is a 400 in the API's error shape" do
    get handbook.search_path(q: "sign\0in"), headers: JSON_HEADERS
    assert_response :bad_request
    assert_equal({"error" => "Request contains a null byte"}, response.parsed_body)

    # The HTML help pages keep the HTML error page
    get handbook.search_path(q: "sign\0in")
    assert_equal "text/html", response.media_type
  end

  test "a vote without the page's csrf_token is a 403, with forgery protection on" do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    post handbook.page_votes_path(@page), params: {helpful: true}, as: :json
    assert_response :forbidden

    get handbook.page_path(@page), headers: JSON_HEADERS
    post handbook.page_votes_path(@page), params: {helpful: true}, as: :json,
      headers: {"X-CSRF-Token" => response.parsed_body["csrf_token"]}
    assert_response :created
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  test "the editor's outline and section writes, as an admin" do
    sign_in_as users(:admin)
    get handbook.sections_path, headers: JSON_HEADERS
    assert_response :success

    post handbook.sections_path, params: {section: {title: "Clubs", roles: ["member"]}}, as: :json
    assert_response :created
    id = response.parsed_body["id"]
    post handbook.sections_path, params: {section: {title: ""}}, as: :json
    assert_response :unprocessable_content
    post handbook.sections_path, params: {section: "Clubs"}, as: :json
    assert_response :bad_request
    patch handbook.section_path(id), params: {section: {roles: []}}, as: :json
    assert_response :success
    patch handbook.move_section_path(id), params: {direction: "up"}, as: :json
    assert_response :no_content
    patch handbook.move_section_path(id), params: {direction: "left"}, as: :json
    assert_response :bad_request
    delete handbook.section_path(id), as: :json
    assert_response :no_content
    delete handbook.section_path(id), as: :json
    assert_response :not_found
  end

  test "page, entry and context writes, as an admin" do
    sign_in_as users(:admin)
    post handbook.section_pages_path(@page.section), params: {page: {title: "Lists"}}, as: :json
    assert_response :created
    page_id = response.parsed_body["id"]
    patch handbook.page_path(page_id), params: {page: {roles: ["member"]}}, as: :json
    assert_response :success
    patch handbook.move_page_path(page_id), params: {direction: "up"}, as: :json
    assert_response :no_content

    post handbook.page_entries_path(page_id), params: {entry: {title: "Making a list", body: "<p>Choose <em>Lists</em>.</p>"}}, as: :json
    assert_response :created
    entry_id = response.parsed_body["id"]
    get handbook.entry_path(entry_id), headers: JSON_HEADERS
    assert_response :success
    patch handbook.entry_path(entry_id), params: {entry: {body: "<p>Choose <strong>Lists</strong>.</p>"}}, as: :json
    assert_response :success
    patch handbook.entry_path(entry_id), params: {entry: {title: ""}}, as: :json
    assert_response :unprocessable_content
    patch handbook.move_entry_path(entry_id), params: {direction: "down"}, as: :json
    assert_response :no_content
    delete handbook.entry_path(entry_id), as: :json
    assert_response :no_content

    post handbook.page_contexts_path(page_id), params: {context: {url: "/shelves"}}, as: :json
    assert_response :created
    context_id = response.parsed_body["id"]
    post handbook.page_contexts_path(page_id), params: {context: {url: "/nowhere"}}, as: :json
    assert_response :unprocessable_content
    post handbook.page_contexts_path(page_id), params: {url: "/shelves"}, as: :json
    assert_response :bad_request
    post handbook.page_entries_path(page_id), params: {title: "Bare", body: "<p>Lost?</p>"}, as: :json
    assert_response :bad_request
    delete handbook.context_path(context_id), as: :json
    assert_response :no_content

    delete handbook.page_path(page_id), as: :json
    assert_response :no_content
  end

  test "editor JSON refuses a member with a 403" do
    sign_in_as users(:member)
    get handbook.sections_path, headers: JSON_HEADERS
    assert_response :forbidden
    patch handbook.page_path(@page), params: {page: {title: "Mine"}}, as: :json
    assert_response :forbidden
  end
end

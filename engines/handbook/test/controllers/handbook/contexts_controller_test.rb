require "test_helper"

class Handbook::ContextsControllerTest < ActionDispatch::IntegrationTest
  EDITOR = {"X-Test-User" => "admin"}.freeze

  setup do
    handbook_pages(:signing_in).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    handbook_pages(:shelf).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
  end

  test "the JSON lookup lists the help for an app URL that the visitor may read" do
    get handbook.context_lookup_path(url: "/books/12", format: :json)

    assert_equal [[handbook_pages(:signing_in).title, handbook.page_path(handbook_pages(:signing_in))]],
      response.parsed_body["pages"].map { it.values_at("title", "path") }

    get handbook.context_lookup_path(url: "/books/12", format: :json), headers: {"X-Test-User" => "member"}
    assert_equal 2, response.parsed_body["pages"].size
  end

  test "the HTML lookup links the same pages" do
    get handbook.context_lookup_path(url: "https://example.com/books/12")

    assert_select "a[href='#{handbook.page_path(handbook_pages(:signing_in))}']"
    assert_select "a", text: "My Shelf", count: 0
  end

  test "a lookup without a URL is a bad request" do
    get handbook.context_lookup_path(format: :json)
    assert_response :bad_request
    assert_equal "Give the app page as ?url=", response.parsed_body["error"]

    get handbook.context_lookup_path(url: {x: 1}, format: :json)
    assert_response :bad_request
  end

  test "an editor pastes a URL and the page gets that route's pattern" do
    page = handbook_pages(:passwords)
    post handbook.page_contexts_path(page), params: {context: {url: "https://example.com/books/new?from=nav"}}, headers: EDITOR

    assert_redirected_to handbook.edit_page_path(page, anchor: "contexts")
    assert_equal [["/books/new", "books", "new"]], page.contexts.pluck(:pattern, :controller_path, :action_name)
  end

  test "a URL the app doesn't serve, or one already listed, is refused with a message" do
    page = handbook_pages(:signing_in)
    assert_no_difference "Handbook::Context.count" do
      post handbook.page_contexts_path(page), params: {context: {url: "/nowhere"}}, headers: EDITOR
      assert_equal "That isn't a page in this app.", flash[:alert]
      post handbook.page_contexts_path(page), params: {context: {url: "/books/99"}}, headers: EDITOR
      assert_match(/already been taken/, flash[:alert])
    end
  end

  test "an editor removes a context" do
    context = handbook_pages(:signing_in).contexts.sole
    assert_difference "Handbook::Context.count", -1 do
      delete handbook.context_path(context), headers: EDITOR
    end
    assert_redirected_to handbook.edit_page_path(handbook_pages(:signing_in), anchor: "contexts")
  end

  test "the page edit form lists its contexts with a way to add more" do
    get handbook.edit_page_path(handbook_pages(:signing_in)), headers: EDITOR

    assert_select "#contexts code", "/books/:id"
    assert_select "#contexts input[name='context[url]']"
  end

  test "a lookup or paste of text that isn't a clean URL is answered, not an error" do
    ["/books/12 a", "/books/é", "/books/%"].each do |url|
      get handbook.context_lookup_path(url: url, format: :json)
      assert_response :success, url
    end
    assert_empty response.parsed_body["pages"]

    post handbook.page_contexts_path(handbook_pages(:signing_in)), params: {context: {url: "/books/%"}}, headers: EDITOR
    assert_equal "That isn't a page in this app.", flash[:alert]
  end
end

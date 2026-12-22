require "test_helper"

# The editor's JSON (#311), so an API host's own front end can edit help like the HTML editor
class Handbook::EditorJsonTest < ActionDispatch::IntegrationTest
  EDITOR = {"X-Test-User" => "admin"}.freeze

  def json(verb, path, params = nil, user: "admin")
    send(verb, path, params: params, as: :json, headers: {"X-Test-User" => user}.compact)
    response.parsed_body
  end

  test "non-editors get a JSON 403, signed in or not" do
    [nil, "member", "moderator"].each do |user|
      assert_equal({"error" => "Only help editors can do that"}, json(:get, handbook.sections_path(format: :json), user: user))
      assert_response :forbidden
    end
    json(:post, handbook.sections_path(format: :json), {section: {title: "X"}}, user: "member")
    assert_response :forbidden
  end

  test "the outline lists every section, page, entry and context, with the roles a form offers" do
    handbook_pages(:shelf).contexts.create!(pattern: "/readings", controller_path: "readings", action_name: "index")

    body = json(:get, handbook.sections_path(format: :json))

    assert_response :success
    assert_equal %w[member moderator admin], body["available_roles"]
    moderating = body["sections"].find { it["title"] == "Moderating" }
    assert_equal %w[moderator admin], moderating["roles"]
    page = body["sections"].flat_map { it["pages"] }.find { it["title"] == handbook_pages(:shelf).title }
    assert_equal [{"id" => page["contexts"].sole["id"], "page_id" => page["id"], "pattern" => "/readings"}], page["contexts"]
    entry = body["sections"].first["pages"].first["entries"].first
    assert_equal %w[anchor id page_id position title], entry.keys.sort
    # The stats the HTML editor shows on a page in edit mode
    assert_equal({"views_count" => 0, "helpful_count" => 0, "unhelpful_count" => 0},
      page.slice("views_count", "helpful_count", "unhelpful_count"))
  end

  test "editor writes need the CSRF token too, with forgery protection on" do
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    assert_equal({"error" => "Invalid CSRF token"}, json(:post, handbook.sections_path(format: :json), {section: {title: "Clubs"}}))
    assert_response :forbidden

    token = json(:get, handbook.page_path(handbook_pages(:signing_in), format: :json))["csrf_token"]
    post handbook.sections_path(format: :json), params: {section: {title: "Clubs"}}, as: :json,
      headers: EDITOR.merge("X-CSRF-Token" => token)
    assert_response :created
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end

  test "sections: create, update, move and delete, with errors in the API's shapes" do
    created = json(:post, handbook.sections_path(format: :json), {section: {title: "Clubs", roles: ["member"]}})
    assert_response :created
    assert_equal({"title" => "Clubs", "roles" => ["member"]}, created.slice("title", "roles"))

    assert_equal ["Title can't be blank"], json(:post, handbook.sections_path(format: :json), {section: {title: ""}})["errors"]
    assert_response :unprocessable_content
    # Not wrapped for the client (Rails' ParamsWrapper would drop an entry's body), so a bare
    # body is a 400, as the spec says
    assert_match "section", json(:post, handbook.sections_path(format: :json), {title: "Clubs"})["error"]
    assert_response :bad_request
    assert_match "section", json(:post, handbook.sections_path(format: :json), {section: "Clubs"})["error"]
    assert_response :bad_request

    updated = json(:patch, handbook.section_path(created["id"], format: :json), {section: {roles: []}})
    assert_equal({"title" => "Clubs", "roles" => []}, updated.slice("title", "roles"))

    json(:patch, handbook.move_section_path(created["id"], format: :json), {direction: "up"})
    assert_response :no_content
    assert_equal created["position"] - 1, Handbook::Section.find(created["id"]).position
    assert_equal "Give direction as up or down", json(:patch, handbook.move_section_path(created["id"], format: :json), {direction: "left"})["error"]
    assert_response :bad_request

    json(:delete, handbook.section_path(created["id"], format: :json))
    assert_response :no_content
    assert_equal({"error" => "Not found"}, json(:patch, handbook.section_path(created["id"], format: :json), {section: {title: "Y"}}))
    assert_response :not_found
  end

  test "pages: create, move to another section, and delete" do
    section = handbook_sections(:getting_started)
    created = json(:post, handbook.section_pages_path(section, format: :json), {page: {title: "Lists", roles: ["member"]}})
    assert_response :created
    assert_equal({"section_id" => section.id, "title" => "Lists", "roles" => ["member"], "contexts" => []},
      created.slice("section_id", "title", "roles", "contexts"))
    assert_equal handbook.page_path(Handbook::Page.find(created["id"])), created["path"]

    moved = json(:patch, handbook.page_path(created["id"], format: :json), {page: {section_id: handbook_sections(:moderating).id}})
    assert_response :success
    assert_equal handbook_sections(:moderating).id, moved["section_id"]
    json(:patch, handbook.page_path(created["id"], format: :json), {page: {section_id: 0}})
    assert_response :unprocessable_content
    json(:patch, handbook.page_path(created["id"], format: :json), {page: {roles: ["owner"]}})
    assert_response :unprocessable_content

    json(:patch, handbook.move_page_path(created["id"], format: :json), {direction: "up"})
    assert_response :no_content
    json(:delete, handbook.page_path(created["id"], format: :json))
    assert_response :no_content
  end

  test "entries: create with a rich-text body, read it back for editing, update, move and delete" do
    page = handbook_pages(:signing_in)
    created = json(:post, handbook.page_entries_path(page, format: :json), {entry: {title: "Remember me", body: "<p>Stay <strong>signed in</strong>.</p>"}})
    assert_response :created
    assert_equal "entry-#{created["id"]}", created["anchor"]
    assert_includes created["body"], "<strong>signed in</strong>"
    assert_includes created["body_html"], "<strong>signed in</strong>"
    json(:post, handbook.page_entries_path(page, format: :json), {title: "Bare", body: "<p>Lost?</p>"})
    assert_response :bad_request

    shown = json(:get, handbook.entry_path(created["id"], format: :json))
    assert_equal created, shown
    get handbook.entry_path(created["id"]), headers: EDITOR
    assert_redirected_to handbook.page_path(page, edit: 1, anchor: created["anchor"])

    updated = json(:patch, handbook.entry_path(created["id"], format: :json), {entry: {body: "<p>Changed</p>"}})
    assert_equal "Remember me", updated["title"]
    assert_equal "Changed", Handbook::Entry.find(created["id"]).search_text
    json(:patch, handbook.entry_path(created["id"], format: :json), {entry: {title: ""}})
    assert_response :unprocessable_content

    json(:patch, handbook.move_entry_path(created["id"], format: :json), {direction: "up"})
    assert_response :no_content
    json(:delete, handbook.entry_path(created["id"], format: :json))
    assert_response :no_content
  end

  test "contexts: add one from a URL, refuse an unknown or repeated one, and remove it" do
    page = handbook_pages(:shelf)
    created = json(:post, handbook.page_contexts_path(page, format: :json), {context: {url: "https://example.com/books/12"}})
    assert_response :created
    assert_equal({"page_id" => page.id, "pattern" => "/books/:id"}, created.slice("page_id", "pattern"))

    assert_equal ["That isn't a page in this app."], json(:post, handbook.page_contexts_path(page, format: :json), {context: {url: "/nowhere"}})["errors"]
    assert_response :unprocessable_content
    json(:post, handbook.page_contexts_path(page, format: :json), {context: {url: "/books/99"}})
    assert_response :unprocessable_content
    [{context: {url: {x: 1}}}, {context: "x"}, {context: ["x"]}, {url: "/books/1"}].each do |params|
      json(:post, handbook.page_contexts_path(page, format: :json), params)
      assert_response :bad_request, params.inspect
    end

    json(:delete, handbook.context_path(created["id"], format: :json))
    assert_response :no_content
    assert_empty page.contexts.reload
  end
end

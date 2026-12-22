require "test_helper"

# Help (the Handbook engine) rendered inside this app's layout, for each kind of visitor
class HelpPagesTest < ActionDispatch::IntegrationTest
  setup do
    section = Handbook::Section.create!(title: "Getting started")
    @public_page = section.pages.create!(title: "Signing in")
    @entry = @public_page.entries.create!(title: "How to sign in", body: "<p>Choose <strong>Sign In</strong>.</p>")
    @member_page = section.pages.create!(title: "My Shelf", roles: %w[member])
    @admin_page = Handbook::Section.create!(title: "Administration", roles: %w[admin]).pages.create!(title: "Users and roles")
  end

  test "a signed-out visitor reads public help in the app's layout" do
    get "/help"

    assert_response :success
    assert_select "nav.navbar a.navbar-brand[href='/']"
    assert_select "nav.navbar a[href='/sign_in']", text: /Sign In/
    assert_select "a[href='#{handbook.page_path(@public_page)}']", "Signing in"
    assert_select "a", text: "My Shelf", count: 0

    get handbook.page_path(@public_page)
    assert_select "section##{@entry.anchor} strong", "Sign In"
    assert_select "link[href*='actiontext']"
    assert_select "script[src*='rich_text']", count: 0
  end

  test "a member gets member pages and the signed-in navbar, avatar and notifications included" do
    user = users(:member)
    user.avatar.attach(io: file_fixture("avatar.png").open, filename: "avatar.png", content_type: "image/png")
    sign_in_as user

    get handbook.page_path(@member_page)

    assert_response :success
    assert_select "a[href='/readings']", "My Shelf"
    assert_select "a[aria-label^='Notifications']"
    assert_select "nav.navbar img[src*='avatar.png']"
    assert_select "a", text: "Edit Help", count: 0
    get handbook.page_path(@admin_page)
    assert_response :not_found
  end

  test "staff hold the member role too, so a moderator sees member pages" do
    sign_in_as users(:moderator)

    get handbook.page_path(@member_page)

    assert_response :success
  end

  test "only an admin gets the Edit Help link, on help pages and app pages alike" do
    sign_in_as users(:admin)

    get "/books"
    assert_select "a[href='#{handbook.sections_path}']", text: /Edit Help/
    get handbook.page_path(@admin_page)
    assert_select "a[href='#{handbook.sections_path}']", text: /Edit Help/
  end

  test "every page links to help" do
    get "/books"

    assert_select "nav.navbar a[href='#{handbook.root_path}']", text: /Help/
  end

  # Bullet runs here, not in the engine's tests, so this is where an outline query that loads
  # more than the HTML uses (contexts are only in its JSON) shows up
  test "an admin opens the editor's outline" do
    @public_page.contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    sign_in_as users(:admin)

    get handbook.sections_path
    assert_response :success
    assert_select "h1", "Edit help"
  end

  test "the entry editor loads Trix and the Action Text styles" do
    sign_in_as users(:admin)

    get handbook.edit_entry_path(@entry)

    assert_response :success
    assert_select "script[src*='rich_text'][type=module]"
    assert_select "link[href*='actiontext']"
    assert_select "trix-editor"
  end

  test "an admin edits an entry and lands on the page in edit mode" do
    sign_in_as users(:admin)

    patch handbook.entry_path(@entry), params: {entry: {title: "Signing in", body: "<p>Edited</p>"}}

    assert_redirected_to handbook.page_path(@public_page, edit: 1, anchor: @entry.anchor)
    follow_redirect!
    assert_select ".alert", text: /Entry saved/
  end

  test "the JSON is filtered the same way" do
    get handbook.root_path, headers: {"Accept" => "application/json"}

    titles = response.parsed_body["sections"].flat_map { it["pages"].pluck("title") }
    assert_includes titles, "Signing in"
    assert_empty titles & ["My Shelf", "Users and roles"]
  end

  test "a signed-out visitor who hits a member page is pointed to sign in" do
    get handbook.page_path(@member_page)

    assert_response :not_found
    assert_select "main a[href='/sign_in']", "Sign in"
  end

  test "the help index varies on Accept, since HTML and JSON share its URL" do
    get handbook.root_path, headers: {"Accept" => "application/json"}

    assert_includes response.headers["Vary"].to_s, "Accept"
  end

  test "the navbar's Help opens a panel of the pages written for the page being shown" do
    @public_page.contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    @member_page.contexts.create!(pattern: "/readings", controller_path: "readings", action_name: "index")
    sign_in_as users(:member)

    get book_path(books(:one))
    assert_select "a[aria-label='Help for this page (1 page)']"
    assert_select "a[data-bs-target='#handbook-help-panel'][href='#{handbook.page_path(@public_page)}']"
    # After the footer, not inside the navbar, whose navbar-expand styles would show it inline
    assert_select "nav.navbar #handbook-help-panel", count: 0
    assert_select "body > #handbook-help-panel[data-handbook-panel-src-value='#{handbook.panel_page_path(@public_page)}']"

    # The root route is the shelf, so its help is the shelf's
    get "/"
    assert_select "#handbook-help-panel[data-handbook-panel-src-value='#{handbook.panel_page_path(@member_page)}']"

    get "/stats"
    assert_select "a.nav-link[title='Help'][href='#{handbook.root_path}']"
    assert_select "a[aria-label^='Help for this page']", count: 0
    assert_select "#handbook-help-panel", count: 0
  end

  test "a signed-out visitor isn't offered help they can't read" do
    @member_page.contexts.create!(pattern: "/books", controller_path: "books", action_name: "index")

    get books_path
    assert_select "a[aria-label^='Help for this page']", count: 0
    assert_select "#handbook-help-panel", count: 0
    assert_select "a.nav-link[title='Help'][href='#{handbook.root_path}']"
  end

  test "a member votes on a help page, and the vote is theirs wherever they sign in" do
    sign_in_as users(:member)

    post handbook.page_votes_path(@public_page), params: {helpful: false}
    follow_redirect!

    assert_select "#handbook-vote button[aria-pressed='true']", "No"
    vote = @public_page.votes.sole
    assert_equal [users(:member).id, nil], [vote.voter_id, vote.voter_token]
    assert_equal 1, @public_page.reload.unhelpful_count
  end

  test "help search answers in the app's layout, from the pages the visitor may read" do
    @member_page.entries.create!(title: "Filtering", body: "<p>Sign in to filter your shelf.</p>")

    get handbook.search_path(q: "sign")
    assert_response :success
    assert_select "nav.navbar a.navbar-brand[href='/']"
    assert_select "h2 a", "Signing in"
    assert_select "h2 a", text: "My Shelf", count: 0

    sign_in_as users(:member)
    get handbook.search_path(q: "sign")
    assert_select "h2 a", text: "My Shelf"
  end
end

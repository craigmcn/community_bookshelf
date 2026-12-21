require "test_helper"

class Handbook::EntriesControllerTest < ActionDispatch::IntegrationTest
  EDITOR = {"X-Test-User" => "admin"}.freeze

  test "an editor adds an entry with a rich-text body" do
    page = handbook_pages(:passwords)
    assert_difference "page.entries.count" do
      post handbook.page_entries_path(page), params: {entry: {title: "How to reset", body: "<p>Choose <em>Forgot password?</em></p>"}}, headers: EDITOR
    end

    entry = page.entries.last
    assert_equal "Choose Forgot password?", entry.search_text
    assert_redirected_to handbook.page_path(page, edit: 1, anchor: "entry-#{entry.id}")
  end

  test "the entry form has a rich-text editor for the body" do
    get handbook.new_page_entry_path(handbook_pages(:passwords)), headers: EDITOR

    assert_select "trix-editor"
  end

  test "an entry body keeps safe formatting and loses scripts" do
    entry = handbook_entries(:sign_in)
    patch handbook.entry_path(entry), params: {entry: {title: entry.title, body: "<p><strong>Sign In</strong><script>alert(1)</script></p>"}}, headers: EDITOR

    html = entry.reload.body.to_s
    assert_includes html, "<strong>Sign In</strong>"
    assert_not_includes html, "<script>"
  end

  test "an editor deletes an entry and lands back on its page" do
    assert_difference "Handbook::Entry.count", -1 do
      delete handbook.entry_path(handbook_entries(:sign_in)), headers: EDITOR
    end
    assert_redirected_to handbook.page_path(handbook_pages(:signing_in), edit: 1)
  end

  test "moving an entry up reorders its page" do
    patch handbook.move_entry_path(handbook_entries(:sign_in)), params: {direction: "up"}, headers: EDITOR

    assert_equal %i[sign_in create_account].map { handbook_entries(it) }, handbook_pages(:signing_in).entries.reload.to_a
  end
end

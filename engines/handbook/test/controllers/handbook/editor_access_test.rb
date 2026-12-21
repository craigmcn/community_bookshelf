require "test_helper"

# Every editor action, for a signed-out visitor and a signed-in non-editor: none may get in.
# Reading pages (home, pages#show) is public and tested in their own controller tests.
class Handbook::EditorAccessTest < ActionDispatch::IntegrationTest
  def editor_requests
    section = handbook_sections(:getting_started)
    page = handbook_pages(:signing_in)
    entry = handbook_entries(:sign_in)
    context = page.contexts.find_or_create_by!(pattern: "/books")
    [
      [:get, handbook.sections_path], [:get, handbook.new_section_path], [:post, handbook.sections_path],
      [:get, handbook.edit_section_path(section)], [:patch, handbook.section_path(section)],
      [:delete, handbook.section_path(section)], [:patch, handbook.move_section_path(section)],
      [:get, handbook.new_section_page_path(section)], [:post, handbook.section_pages_path(section)],
      [:get, handbook.edit_page_path(page)], [:patch, handbook.page_path(page)],
      [:delete, handbook.page_path(page)], [:patch, handbook.move_page_path(page)],
      [:get, handbook.new_page_entry_path(page)], [:post, handbook.page_entries_path(page)],
      [:get, handbook.edit_entry_path(entry)], [:patch, handbook.entry_path(entry)],
      [:delete, handbook.entry_path(entry)], [:patch, handbook.move_entry_path(entry)],
      [:post, handbook.page_contexts_path(page)], [:delete, handbook.context_path(context)]
    ]
  end

  test "a signed-out visitor can't reach any editor action" do
    editor_requests.each do |verb, path|
      public_send(verb, path)
      assert_response :forbidden, "#{verb.upcase} #{path}"
    end
  end

  test "a signed-in non-editor can't reach any editor action, and nothing changes" do
    requests = editor_requests
    assert_no_difference ["Handbook::Section.count", "Handbook::Page.count", "Handbook::Entry.count", "Handbook::Context.count"] do
      requests.each do |verb, path|
        public_send(verb, path, headers: {"X-Test-User" => "moderator"})
        assert_response :forbidden, "#{verb.upcase} #{path}"
      end
    end
  end
end

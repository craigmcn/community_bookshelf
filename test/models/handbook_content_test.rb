require "test_helper"

# The engine's tests run on its dummy app; this checks the migration installed here matches.
class HandbookContentTest < ActiveSupport::TestCase
  test "help content saves to this app's tables, with an Action Text body" do
    section = Handbook::Section.create!(title: "Getting started")
    page = section.pages.create!(title: "Signing in", roles: ["member"])
    entry = page.entries.create!(title: "How to sign in", body: "<p>Choose <strong>Sign In</strong>.</p>")

    assert_equal "Choose Sign In.", entry.reload.search_text
    assert page.visible_to?(Handbook.config.roles_for(users(:member)))
    assert_not page.visible_to?(Handbook.config.roles_for(nil))
  end
end

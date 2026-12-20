require "test_helper"

class Handbook::EntryTest < ActiveSupport::TestCase
  test "keeps a plain-text copy of the body for search" do
    entry = handbook_pages(:passwords).entries.create!(title: "Reset", body: "<p>Choose <strong>Forgot password?</strong></p>")

    assert_equal "Choose Forgot password?", entry.search_text
    assert_equal "Choose Forgot password?", entry.body.to_plain_text
  end

  test "the anchor matches to_param, so links to an entry survive a renamed title" do
    entry = handbook_entries(:sign_in)

    assert_equal "#{entry.id}-how-to-sign-in-and-out", entry.anchor
  end

  test "needs a title" do
    assert_not Handbook::Entry.new(page: handbook_pages(:passwords)).valid?
  end
end

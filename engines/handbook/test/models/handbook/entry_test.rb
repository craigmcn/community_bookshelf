require "test_helper"

class Handbook::EntryTest < ActiveSupport::TestCase
  test "keeps a plain-text copy of the body for search" do
    entry = handbook_pages(:passwords).entries.create!(title: "Reset", body: "<p>Choose <strong>Forgot password?</strong></p>")

    assert_equal "Choose Forgot password?", entry.search_text
    assert_equal "Choose Forgot password?", entry.body.to_plain_text
  end

  test "an entry without a body saves no rich-text row" do
    assert_no_difference "ActionText::RichText.count" do
      entry = handbook_pages(:passwords).entries.create!(title: "Empty")
      assert_equal "", entry.search_text
    end
  end

  test "the anchor is id-only, so links to an entry survive a renamed title" do
    entry = handbook_entries(:sign_in)

    assert_equal "entry-#{entry.id}", entry.anchor
  end

  test "needs a title" do
    assert_not Handbook::Entry.new(page: handbook_pages(:passwords)).valid?
  end
end

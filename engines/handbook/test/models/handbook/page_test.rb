require "test_helper"

class Handbook::PageTest < ActiveSupport::TestCase
  test "needs a title and a section" do
    page = Handbook::Page.new

    assert_not page.valid?
    assert_includes page.errors[:title], "can't be blank"
    assert_includes page.errors[:section], "must exist"
  end

  test "a page in a restricted section stays restricted even if the page itself is public" do
    page = handbook_pages(:editing_books)

    assert page.public?
    assert_not page.visible_to?(%w[member])
    assert page.visible_to?(%w[admin])
  end

  test "a restricted page in a public section needs one of its roles" do
    page = handbook_pages(:shelf)

    assert page.visible_to?(%w[member])
    assert_not page.visible_to?([])
  end

  test "entries come in position order" do
    assert_equal %w[create_account sign_in].map { handbook_entries(it) }, handbook_pages(:signing_in).entries.to_a
  end

  test "the Wilson score favours many agreeing votes over one" do
    page = handbook_pages(:passwords)

    assert_equal 0.0, page.wilson_score
    one = Handbook::Page.new(helpful_count: 1, unhelpful_count: 0).wilson_score
    many = Handbook::Page.new(helpful_count: 18, unhelpful_count: 2).wilson_score
    assert_in_delta 0.2065, one, 0.0001
    assert_operator many, :>, one
    assert_operator many, :<, 0.9
  end
end

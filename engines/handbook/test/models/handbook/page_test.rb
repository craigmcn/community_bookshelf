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

  test "effective roles combine the section's and the page's" do
    page = handbook_pages(:editing_books)
    assert_equal %w[moderator admin], page.effective_roles

    page.roles = %w[admin]
    assert_equal %w[admin], page.effective_roles
    page.roles = %w[member]
    assert_equal [], page.effective_roles
    assert_nil handbook_pages(:signing_in).effective_roles
    assert_equal %w[member], handbook_pages(:shelf).effective_roles
  end
end

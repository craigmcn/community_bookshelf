require "test_helper"

class Handbook::ContextTest < ActiveSupport::TestCase
  test "a pattern maps to a page once" do
    page = handbook_pages(:shelf)
    page.contexts.create!(pattern: "/readings")

    duplicate = page.contexts.build(pattern: "/readings")
    assert_not duplicate.valid?
    assert handbook_pages(:passwords).contexts.build(pattern: "/readings").valid?
  end
end

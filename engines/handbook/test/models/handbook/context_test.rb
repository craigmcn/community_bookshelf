require "test_helper"

class Handbook::ContextTest < ActiveSupport::TestCase
  test "a pattern maps to a page once" do
    page = handbook_pages(:shelf)
    page.contexts.create!(pattern: "/readings")

    duplicate = page.contexts.build(pattern: "/readings/")
    assert_not duplicate.valid?
    assert handbook_pages(:passwords).contexts.build(pattern: "/readings").valid?
  end

  test "a pattern is a path, without a query or a host" do
    assert_not handbook_pages(:shelf).contexts.build(pattern: "readings").valid?
    assert_equal "/readings", handbook_pages(:shelf).contexts.create!(pattern: "/readings?status=reading").pattern
  end

  test "a parameter matches one segment, and a glob the rest" do
    context = Handbook::Context.new(pattern: "/books/:id/edit")
    assert context.matches?("/books/12/edit")
    assert_not context.matches?("/books/12")
    assert_not context.matches?("/books/12/edit/more")
    assert Handbook::Context.new(pattern: "/files/*path").matches?("/files/a/b.txt")
    assert Handbook::Context.new(pattern: "/").matches?("/")
  end

  test "literal segments make a pattern more specific" do
    assert_operator Handbook::Context.new(pattern: "/books/new").specificity, :>, Handbook::Context.new(pattern: "/books/:id").specificity
  end

  test "a failed create or update keeps the help of the form it re-renders" do
    context = handbook_pages(:signing_in).contexts.create!(pattern: "/books/new", controller_path: "books", action_name: "new")

    assert_includes Handbook::Context.for_route("books", "create"), context
    assert_empty Handbook::Context.for_route("books", "update")
  end
end

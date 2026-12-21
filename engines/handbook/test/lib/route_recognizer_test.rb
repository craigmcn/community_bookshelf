require "test_helper"

class Handbook::RouteRecognizerTest < ActiveSupport::TestCase
  def recognize(input) = Handbook::RouteRecognizer.call(input)

  test "a pasted URL becomes its route's pattern, controller and action" do
    route = recognize("https://example.com/books/12?sort=title#reviews")

    assert_equal ["/books/:id", "books", "show"], [route.pattern, route.controller_path, route.action_name]
  end

  test "a literal route beats a parameter, and the root has a route of its own" do
    assert_equal "/books/new", recognize("/books/new").pattern
    assert_equal ["/", "books", "index"], recognize("/").to_h.values
  end

  test "a pattern recognizes like a URL, and trailing slashes don't matter" do
    assert_equal "/books/:id", recognize("/books/:id/").pattern
  end

  test "nothing for paths the app doesn't serve, the help itself, or framework endpoints" do
    assert_nil recognize("/nowhere")
    assert_nil recognize("/help/pages/1")
    assert_nil recognize("/up")
    assert_nil recognize("not a url at all")
    assert_nil recognize("")
  end

  test "text a browser would percent-encode is encoded, and what can't be a path is nothing" do
    assert_equal "/books/:id", recognize("/books/é").pattern
    assert_equal "/books/%C3%A9", Handbook::RouteRecognizer.normalize("/books/é")
    assert_equal "/books/12%20a", Handbook::RouteRecognizer.normalize("/books/12 a")
    assert_nil recognize("/books/%")
    assert_nil recognize("/books/#{"a" * Handbook::RouteRecognizer::MAX_LENGTH}")
  end
end

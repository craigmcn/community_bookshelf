require "test_helper"

class Handbook::ContextResolverTest < ActiveSupport::TestCase
  setup do
    handbook_pages(:signing_in).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
    handbook_pages(:passwords).contexts.create!(pattern: "/books/new", controller_path: "books", action_name: "new")
    handbook_pages(:shelf).contexts.create!(pattern: "/books", controller_path: "books", action_name: "index")
    handbook_pages(:editing_books).contexts.create!(pattern: "/books/:id", controller_path: "books", action_name: "show")
  end

  def pages(roles: %w[moderator member], editor: false, **) = Handbook::ContextResolver.new(roles: roles, editor: editor).pages(**).to_a

  test "a request's controller and action find their pages, in outline order" do
    assert_equal [handbook_pages(:signing_in), handbook_pages(:editing_books)], pages(path: "/books/12", controller_path: "books", action_name: "show")
  end

  test "without a request, the path is recognized against the host's routes" do
    assert_equal [handbook_pages(:passwords)], pages(path: "https://example.com/books/new?x=1")
  end

  test "the root reaches its page through its route, though no pattern names it" do
    assert_equal [handbook_pages(:shelf)], pages(path: "/", controller_path: "books", action_name: "index")
  end

  test "a route's contexts don't leak to its neighbours through their patterns" do
    assert_equal [handbook_pages(:passwords)], pages(path: "/books/new", controller_path: "books", action_name: "new")
  end

  test "contexts stored without a route (a host with no HTML routes) match by pattern, most specific first" do
    Handbook::Context.update_all(controller_path: nil, action_name: nil)

    assert_equal [handbook_pages(:passwords)], pages(path: "/books/new", controller_path: "api/spa", action_name: "show")
    assert_equal [handbook_pages(:signing_in), handbook_pages(:editing_books)], pages(path: "/books/7", controller_path: "api/spa", action_name: "show")
  end

  test "pages the reader can't see are left out, unless they edit" do
    assert_equal [handbook_pages(:signing_in)], pages(roles: %w[member], path: "/books/12")
    assert_equal [handbook_pages(:signing_in)], pages(roles: [], path: "/books/12")
    assert_equal 2, pages(roles: [], editor: true, path: "/books/12").size
  end

  test "nothing for a path no context covers, or no path at all" do
    assert_empty pages(path: "/nowhere")
    assert_empty pages(path: "")
  end
end

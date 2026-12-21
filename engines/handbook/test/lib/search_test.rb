require "test_helper"

# Both adapters run on the dummy app's Postgres, so the same cases check each of them
module Handbook::SearchCases
  extend ActiveSupport::Concern

  included do
    setup do
      @previous = Handbook.config.search
      Handbook.config.search = adapter
      @reset = Handbook::Entry.create!(page: handbook_pages(:passwords), title: "Resetting your password",
        body: "<p>Choose <strong>Forgot password</strong> on the sign-in page and follow the emailed link.</p>")
      @shelf = Handbook::Entry.create!(page: handbook_pages(:shelf), title: "Filtering your shelf",
        body: "<p>Filter readings by status, rating or tag. Your password is never shown here.</p>")
      @delete = Handbook::Entry.create!(page: handbook_pages(:editing_books), title: "Deleting a book",
        body: "<p>Deleting a book removes its readings, buddy reads and clubs.</p>")
    end

    teardown { Handbook.config.search = @previous }
  end

  def search(input, pages: Handbook::Page.all) = Handbook::Search.call(Handbook::QueryParser.parse(input), pages:)

  def page_titles(results) = results.map { it.page.title }

  def test_finds_words_in_entry_text_and_ranks_title_matches_first
    results = search("password")

    assert_equal ["Recovering your password", "My Shelf"], page_titles(results)
    assert_equal [@reset], results.first.entries
  end

  def test_only_searches_the_pages_given
    results = search("password", pages: Handbook::Page.where.not(id: handbook_pages(:shelf).id))

    assert_equal ["Recovering your password"], page_titles(results)
  end

  def test_required_and_excluded_terms
    assert_equal ["My Shelf"], page_titles(search("+password +rating"))
    assert_equal ["Recovering your password"], page_titles(search("password -rating"))
    assert_empty search("+password +clubs")
  end

  def test_optional_terms_match_any_and_count_toward_rank
    assert_equal ["Editing and deleting books", "My Shelf"], page_titles(search("clubs buddy tag"))
  end

  def test_phrases_match_words_together_in_order
    assert_equal ["Recovering your password"], page_titles(search(%("forgot password")))
    assert_empty search(%("password forgot"))
  end

  def test_page_and_section_titles_count
    assert_equal ["Editing and deleting books"], page_titles(search("+moderating +buddy"))
    assert_equal [@shelf], search("+shelf +status").first.entries
  end

  def test_like_wildcards_are_literal
    assert_empty search("pass%d")
    assert_empty search("passwo_d")
  end

  def test_a_blank_query_finds_nothing
    assert_empty search("-password")
  end

  def test_only_stop_words_and_an_exclusion_find_nothing_on_postgres_and_only_literal_matches_on_like
    results = search("the -club")

    if adapter == :postgres
      assert_empty results
    else
      assert results.all? { |result| result.entries.all? { "#{it.title} #{it.search_text} #{result.page.title} #{result.page.section.title}".downcase.include?("the") } }
    end
  end

  def test_caps_entries_per_page
    4.times { Handbook::Entry.create!(page: handbook_pages(:passwords), title: "Password tip #{it}") }

    assert_equal Handbook::Search::ENTRIES_PER_PAGE, search("password").first.entries.size
  end
end

class Handbook::PostgresSearchTest < ActiveSupport::TestCase
  include Handbook::SearchCases

  def adapter = :postgres

  test "matches other forms of a word" do
    assert_equal ["Editing and deleting books"], page_titles(search("+club +delete"))
  end

  test "a stop word alone finds nothing instead of everything" do
    assert_empty search("the")
  end
end

class Handbook::LikeSearchTest < ActiveSupport::TestCase
  include Handbook::SearchCases

  def adapter = :like

  test "matches part of a word" do
    assert_equal ["Recovering your password"], page_titles(search("+forgot +pass"))
  end
end

class Handbook::SearchAdapterTest < ActiveSupport::TestCase
  test "auto picks Postgres on Postgres" do
    previous = Handbook.config.search
    Handbook.config.search = :auto

    assert_equal Handbook::Search::PostgresAdapter, Handbook::Search.adapter
  ensure
    Handbook.config.search = previous
  end
end

class Handbook::SearchExcerptTest < ActiveSupport::TestCase
  test "short text comes back whole, squished" do
    assert_equal "Sign in from the menu.", Handbook::Search.excerpt("Sign in\n\nfrom the menu.", /menu/)
  end

  test "long text is cut around the first match at word boundaries" do
    text = "#{"lead-in words " * 30}the password field #{"trailing words " * 30}"
    excerpt = Handbook::Search.excerpt(text, /password/, length: 80)

    assert excerpt.start_with?("…lead-in")
    assert excerpt.end_with?("words…")
    assert_includes excerpt, "the password field"
    assert_operator excerpt.length, :<=, 82
  end

  test "a match inside a long word stays in the excerpt" do
    text = "#{"a" * 60}password #{"b " * 150}"
    excerpt = Handbook::Search.excerpt(text, /password/, length: 80)

    assert_includes excerpt, "password"
  end

  test "with no match it starts at the beginning" do
    excerpt = Handbook::Search.excerpt("word " * 100, nil, length: 40)

    assert excerpt.start_with?("word")
    assert excerpt.end_with?("…")
  end
end

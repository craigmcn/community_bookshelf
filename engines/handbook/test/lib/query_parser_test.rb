require "test_helper"

class Handbook::QueryParserTest < ActiveSupport::TestCase
  def parse(input) = Handbook::QueryParser.parse(input)

  def texts(terms) = terms.map(&:text)

  test "splits required, excluded and optional words" do
    query = parse("+shelf -club reading")

    assert_equal ["shelf"], texts(query.required)
    assert_equal ["club"], texts(query.excluded)
    assert_equal ["reading"], texts(query.optional)
  end

  test "a quoted phrase takes the sign in front of it" do
    query = parse(%("reset password" +"sign in" -"book club"))

    assert_equal ["reset password"], texts(query.optional)
    assert_equal ["sign in"], texts(query.required)
    assert_equal ["book club"], texts(query.excluded)
    assert query.optional.first.phrase
  end

  test "an unclosed quote runs to the end and a one-word phrase is a word" do
    query = parse(%("password" "forgot my   password))

    assert_equal ["password", "forgot my password"], texts(query.optional)
    assert_equal [false, true], query.optional.map(&:phrase)
  end

  test "punctuation around a word is dropped, but not inside it" do
    query = parse(%(password, (e-mail) don't! - + "" -))

    assert_equal ["password", "e-mail", "don't"], texts(query.optional)
    assert_empty query.excluded
  end

  test "repeats collapse, and a required word isn't also optional" do
    query = parse("Shelf +shelf SHELF -club -Club")

    assert_equal ["shelf"], texts(query.required)
    assert_empty query.optional
    assert_equal ["club"], texts(query.excluded)
  end

  test "a query with nothing to look for is blank" do
    assert parse("").blank?
    assert parse(nil).blank?
    assert parse("-club").blank?
    assert_not parse("club").blank?
  end

  test "long input and many terms are capped" do
    query = parse((1..30).map { "word#{it}" }.join(" "))
    assert_equal Handbook::QueryParser::MAX_TERMS, query.optional.size

    query = parse("a" * 500)
    assert_equal Handbook::QueryParser::MAX_LENGTH, query.optional.first.text.length
  end

  test "the highlight pattern finds words, their plurals and phrases across spaces" do
    pattern = parse(%(passwords "sign in" -club)).highlight_pattern

    assert_equal "Password", "Reset your Password"[pattern]
    assert_equal "passwords", "two passwords"[pattern], "marks the whole word"
    assert_match pattern, "Sign\nin from the menu"
    assert_match pattern, "sign, in", "phrases cross punctuation, as Postgres's do"
    assert_no_match pattern, "the book club"
    assert_no_match pattern, "a bypassword", "matches only at the start of a word"
    assert_nil parse("-club").highlight_pattern
  end

  test "highlighting drops an ending only from a stem of four letters or more" do
    pattern = parse("speed notes delete").highlight_pattern

    assert_equal %w[speeds notes Deleting], "special speeds nothing notes Deleting".scan(pattern)
  end
end

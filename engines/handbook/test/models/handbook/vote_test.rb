require "test_helper"

class Handbook::VoteTest < ActiveSupport::TestCase
  test "needs exactly one of a user id or a visitor token" do
    page = handbook_pages(:passwords)

    assert Handbook::Vote.new(page: page, voter_id: 1, helpful: true).valid?
    assert Handbook::Vote.new(page: page, voter_token: "abc", helpful: false).valid?
    assert_not Handbook::Vote.new(page: page, helpful: true).valid?
    assert_not Handbook::Vote.new(page: page, voter_id: 1, voter_token: "abc", helpful: true).valid?
  end

  test "helpful must be set" do
    assert_not Handbook::Vote.new(page: handbook_pages(:passwords), voter_id: 1).valid?
  end

  test "a vote counts once, and changing it moves the count rather than adding to it" do
    page = handbook_pages(:passwords)

    Handbook::Vote.record!(page: page, helpful: true, voter_token: "abc")
    Handbook::Vote.record!(page: page, helpful: true, voter_token: "abc")
    assert_equal [1, 0], page.reload.values_at(:helpful_count, :unhelpful_count)

    Handbook::Vote.record!(page: page, helpful: false, voter_token: "abc")
    Handbook::Vote.record!(page: page, helpful: true, voter_id: 7)
    assert_equal [1, 1], page.reload.values_at(:helpful_count, :unhelpful_count)
    assert_equal 2, page.votes.count
  end

  test "a first vote that loses an insert race changes the winner's row instead" do
    page = handbook_pages(:passwords)
    Handbook::Vote.record!(page: page, helpful: true, voter_token: "abc")
    # The first lookup misses the row, as if the other request hadn't committed yet
    racing = Handbook::Vote.all.extending(Module.new { def find_or_initialize_by(**) = new(**) })
    lookups = 0
    Handbook::Vote.singleton_class.alias_method(:original_lock, :lock)
    Handbook::Vote.define_singleton_method(:lock) { |*| ((lookups += 1) == 1) ? racing : original_lock }
    begin
      Handbook::Vote.record!(page: page, helpful: false, voter_token: "abc")
    ensure
      # lock itself lives in an ancestor (ActiveRecord::Querying), so removing both restores it
      Handbook::Vote.singleton_class.remove_method(:lock, :original_lock)
    end

    assert_equal 2, lookups
    assert_equal [0, 1], page.reload.values_at(:helpful_count, :unhelpful_count)
  end
end

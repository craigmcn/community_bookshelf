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
end

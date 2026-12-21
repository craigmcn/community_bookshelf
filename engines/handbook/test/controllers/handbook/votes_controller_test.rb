require "test_helper"

class Handbook::VotesControllerTest < ActionDispatch::IntegrationTest
  setup { @page = handbook_pages(:signing_in) }

  test "a signed-out visitor votes once per page with a signed cookie, and can change their mind" do
    post handbook.page_votes_path(@page), params: {helpful: true}

    assert_redirected_to handbook.page_path(@page, anchor: "handbook-vote")
    assert cookies[:handbook_voter].present?
    vote = @page.votes.sole
    assert vote.voter_token.present?
    assert_nil vote.voter_id

    post handbook.page_votes_path(@page), params: {helpful: false}
    assert_equal [0, 1], @page.reload.values_at(:helpful_count, :unhelpful_count)
    assert_equal 1, @page.votes.count

    follow_redirect!
    assert_select "#handbook-vote button[aria-pressed='true']", "No"
    assert_select "#handbook-vote [role='status']", /Thanks/
  end

  test "a signed-in voter's vote is theirs, not the browser's" do
    post handbook.page_votes_path(@page, format: :json), params: {helpful: true}, headers: {"X-Test-User" => "member"}

    assert_response :created
    assert_equal({"vote" => true}, response.parsed_body)
    assert_equal [1, nil], @page.votes.sole.values_at(:voter_id, :voter_token)
    assert_nil cookies[:handbook_voter].presence

    get handbook.page_path(@page, format: :json), headers: {"X-Test-User" => "member"}
    assert_equal true, response.parsed_body["vote"]
    get handbook.page_path(@page, format: :json)
    assert_nil response.parsed_body["vote"]
  end

  test "a vote from the help panel brings the panel back" do
    post handbook.page_votes_path(@page), params: {helpful: true}, headers: {"Turbo-Frame" => "handbook_panel_page"}

    assert_redirected_to handbook.panel_page_path(@page)
  end

  test "a page the voter can't read, or an answer that isn't yes or no, records nothing" do
    assert_no_difference "Handbook::Vote.count" do
      post handbook.page_votes_path(handbook_pages(:shelf), format: :json), params: {helpful: true}
      assert_response :not_found

      post handbook.page_votes_path(@page, format: :json), params: {helpful: "maybe"}
      assert_response :bad_request
      post handbook.page_votes_path(@page, format: :json)
      assert_response :bad_request
    end
  end
end

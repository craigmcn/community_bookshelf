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
    # The clicked button was replaced, so the pressed one takes focus, described by the status
    assert_select "#handbook-vote button[aria-pressed='true'][autofocus]", "No"
    assert_select "#handbook-vote [role='group'][aria-describedby='handbook-vote-status']"
    assert_select "#handbook-vote-status[role='status']", /Thanks/

    get handbook.page_path(@page)
    assert_select "#handbook-vote button[autofocus]", count: 0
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

  test "a vote that fails inside the panel answers with the panel, not a page without its frame" do
    frame = {"Turbo-Frame" => "handbook_panel_page"}

    post handbook.page_votes_path(@page), params: {helpful: "maybe"}, headers: frame
    assert_redirected_to handbook.panel_page_path(@page.id)
    follow_redirect! headers: frame
    assert_select "turbo-frame#handbook_panel_page #handbook-vote-status", "Give helpful as true or false"

    post handbook.page_votes_path(handbook_pages(:shelf)), params: {helpful: true}, headers: frame
    assert_response :not_found
    assert_select "turbo-frame#handbook_panel_page", /isn't available/
  end

  test "before any vote the status is there, empty, so a screen reader hears it fill" do
    get handbook.page_path(@page)

    assert_select "#handbook-vote-status[role='status']", ""
  end

  test "with forgery protection on, a JSON vote needs the page's csrf_token, and a bad one is a JSON 403" do
    with_forgery_protection do
      post handbook.page_votes_path(@page, format: :json), params: {helpful: true}
      assert_response :forbidden
      assert_equal({"error" => "Invalid CSRF token"}, response.parsed_body)

      get handbook.page_path(@page, format: :json)
      token = response.parsed_body.fetch("csrf_token")
      post handbook.page_votes_path(@page, format: :json), params: {helpful: true}, headers: {"X-CSRF-Token" => token}
      assert_response :created
    end
  end

  # A browser app on another origin (bookshelf-spa) votes with the token; Rails' Origin check
  # would refuse it, so JSON checks only the token, as the host's /api/v1 does
  test "with forgery protection on, a JSON vote from another origin works with the token" do
    with_forgery_protection do
      get handbook.page_path(@page, format: :json)
      token = response.parsed_body.fetch("csrf_token")
      post handbook.page_votes_path(@page, format: :json), params: {helpful: true},
        headers: {"X-CSRF-Token" => token, "Origin" => "http://localhost:3150"}
      assert_response :created

      post handbook.page_votes_path(@page, format: :json), params: {helpful: false}, headers: {"Origin" => "http://localhost:3150"}
      assert_response :forbidden
    end
  end

  test "with forgery protection on, an HTML vote without a token gets Rails' own 422" do
    with_forgery_protection do
      post handbook.page_votes_path(@page), params: {helpful: true}
      assert_response :unprocessable_content
      assert_equal 0, @page.votes.count
    end
  end

  private

  def with_forgery_protection
    previous = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true
    yield
  ensure
    ActionController::Base.allow_forgery_protection = previous
  end
end

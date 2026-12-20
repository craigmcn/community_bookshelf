require "test_helper"

class Api::V1::ReadingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @reading = readings(:one)
  end

  test "no token is rejected" do
    get api_v1_readings_url
    assert_response :unauthorized
  end

  test "garbage token is rejected" do
    get api_v1_readings_url, headers: {"Authorization" => "Bearer not-a-real-token"}
    assert_response :unauthorized
  end

  test "member's index only shows their own readings" do
    Reading.create!(user: users(:admin), book: books(:two), status: :reading)

    get api_v1_readings_url, headers: auth_headers(users(:member))

    assert_response :success
    book_ids = JSON.parse(response.body)["readings"].pluck("book_id")
    assert_includes book_ids, @reading.book_id
    assert_not_includes book_ids, books(:two).id
  end

  test "index breaks updated_at ties by newest id, so paging is stable" do
    older = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    newer = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    tied_at = 1.day.from_now
    [older, newer].each { |reading| reading.update_column(:updated_at, tied_at) }

    get api_v1_readings_url, headers: auth_headers(users(:member))

    ids = JSON.parse(response.body)["readings"].pluck("id")
    assert_equal [newer.id, older.id], ids.first(2)
  end

  test "moderator's index shows every user's readings" do
    other_reading = Reading.create!(user: users(:admin), book: books(:two), status: :reading)

    get api_v1_readings_url, headers: auth_headers(users(:moderator))

    assert_response :success
    ids = JSON.parse(response.body)["readings"].pluck("id")
    assert_includes ids, @reading.id
    assert_includes ids, other_reading.id
  end

  test "index nests each reading's book, without its tag lists" do
    get api_v1_readings_url, headers: auth_headers(users(:member))

    book = JSON.parse(response.body)["readings"].first["book"]
    assert_equal books(:one).title, book["title"]
    assert_equal books(:one).author, book["author"]
    assert_includes book.keys, "cover_url"
    assert_not_includes book.keys, "tag_list"
  end

  # Bullet raises on an N+1, but needs two books to see one.
  test "index loads several readings' books without a query per book" do
    Reading.create!(user: users(:member), book: books(:two), status: :reading)

    get api_v1_readings_url, headers: auth_headers(users(:member))

    assert_response :success
    assert_equal [books(:one).title, books(:two).title].sort, JSON.parse(response.body)["readings"].map { |r| r["book"]["title"] }.sort
  end

  test "mine=true limits a moderator's index to their own readings" do
    own = Reading.create!(user: users(:moderator), book: books(:two), status: :reading)

    get api_v1_readings_url, params: {mine: "true"}, headers: auth_headers(users(:moderator))

    assert_equal [own.id], JSON.parse(response.body)["readings"].pluck("id")
  end

  test "book_id limits the index to readings of that book" do
    other = Reading.create!(user: users(:member), book: books(:two), status: :reading)

    get api_v1_readings_url, params: {book_id: books(:two).id}, headers: auth_headers(users(:member))

    assert_equal [other.id], JSON.parse(response.body)["readings"].pluck("id")
  end

  test "a book_id that isn't a book matches nothing, and a blank one is ignored" do
    ["not-a-book", "#{@reading.book_id}abc", "#{@reading.book_id}.9", "#{@reading.book_id},#{books(:two).id}", "-#{@reading.book_id}"].each do |book_id|
      get api_v1_readings_url, params: {book_id: book_id}, headers: auth_headers(users(:member))
      assert_empty JSON.parse(response.body)["readings"], book_id
    end

    get api_v1_readings_url, params: {book_id: "9" * 30}, headers: auth_headers(users(:member))
    assert_response :success
    assert_empty JSON.parse(response.body)["readings"]

    get api_v1_readings_url, params: {book_id: ""}, headers: auth_headers(users(:member))
    assert_equal [@reading.id], JSON.parse(response.body)["readings"].pluck("id")
  end

  test "an array or hash book_id is ignored" do
    get api_v1_readings_url, params: {book_id: {k: "1"}}, headers: auth_headers(users(:member))
    assert_equal [@reading.id], JSON.parse(response.body)["readings"].pluck("id")

    get api_v1_readings_url, params: {book_id: ["1"]}, headers: auth_headers(users(:member))
    assert_equal [@reading.id], JSON.parse(response.body)["readings"].pluck("id")
  end

  test "member can show their own reading" do
    get api_v1_reading_url(@reading), headers: auth_headers(users(:member))
    assert_response :success
  end

  test "non-owner cannot show a reading with a private review" do
    @reading.update!(is_review_public: false)
    other_member = User.create!(email: "other@example.com", password: User::DEFAULT_PASSWORD)

    get api_v1_reading_url(@reading), headers: auth_headers(other_member)

    assert_response :forbidden
  end

  test "member can create a reading" do
    assert_difference "Reading.count" do
      post api_v1_readings_url, params: {reading: {book_id: books(:two).id, status: "reading"}}, headers: auth_headers(users(:member))
    end
    assert_response :created
  end

  test "create with invalid params returns 422 with errors" do
    assert_no_difference "Reading.count" do
      post api_v1_readings_url, params: {reading: {book_id: books(:two).id, status: nil}}, headers: auth_headers(users(:member))
    end
    assert_response :unprocessable_content
    assert JSON.parse(response.body)["errors"].present?
  end

  test "an unknown enum value or a null is_review_public is a 422, not a 500" do
    [{format: "vinyl"}, {status: "abandoned"}, {rating: "six"}, {is_review_public: nil}].each do |attrs|
      assert_no_difference "Reading.count" do
        post api_v1_readings_url, params: {reading: {book_id: books(:two).id, status: "reading"}.merge(attrs)},
          headers: auth_headers(users(:member)), as: :json
      end
      assert_response :unprocessable_content, attrs.inspect
      assert JSON.parse(response.body)["errors"].present?, attrs.inspect

      patch api_v1_reading_url(@reading), params: {reading: attrs}, headers: auth_headers(users(:member)), as: :json
      assert_response :unprocessable_content, attrs.inspect
    end
  end

  test "member can update their own reading" do
    patch api_v1_reading_url(@reading), params: {reading: {book_id: @reading.book_id, status: "finished"}}, headers: auth_headers(users(:member))
    assert_response :success
    assert_equal "finished", @reading.reload.status
  end

  test "member can soft-delete their own reading" do
    assert_no_difference "Reading.unscoped.count" do
      delete api_v1_reading_url(@reading), headers: auth_headers(users(:member))
    end
    assert_response :no_content
    assert_not_nil @reading.reload.deleted_at
  end

  test "member cannot destroy another member's reading" do
    other = Reading.create!(user: users(:moderator), book: books(:two), status: :reading)
    delete api_v1_reading_url(other), headers: auth_headers(users(:member))
    assert_response :forbidden
    assert_nil other.reload.deleted_at
  end

  test "moderator destroy soft-deletes a reading" do
    assert_no_difference "Reading.unscoped.count" do
      delete api_v1_reading_url(@reading), headers: auth_headers(users(:moderator))
    end
    assert_response :no_content
    assert_not_nil @reading.reload.deleted_at
  end

  test "moderator deleting another member's reading writes an audit entry" do
    assert_difference "AuditLog.count", 1 do
      delete api_v1_reading_url(@reading), headers: auth_headers(users(:moderator))
    end
    log = AuditLog.last
    assert_equal "destroy_reading", log.action
    assert_equal users(:moderator), log.actor
    assert_equal ["Reading", @reading.id], [log.subject_type, log.subject_id]
    assert_equal({"owner_email" => @reading.user.email, "book_title" => @reading.book.title}, log.details)
  end

  # Ownership, not role, decides: a moderator removing their own reading is routine.
  test "moderator deleting their own reading writes no audit entry" do
    own = Reading.create!(user: users(:moderator), book: books(:two), status: :reading)

    assert_no_difference "AuditLog.count" do
      delete api_v1_reading_url(own), headers: auth_headers(users(:moderator))
    end
    assert_response :no_content
    assert_not_nil own.reload.deleted_at
  end

  test "member deleting their own reading writes no audit entry" do
    assert_no_difference "AuditLog.count" do
      delete api_v1_reading_url(@reading), headers: auth_headers(users(:member))
    end
  end

  test "a read:readings-only token cannot create a reading" do
    assert_no_difference "Reading.unscoped.count" do
      post api_v1_readings_url, params: {reading: {book_id: books(:two).id, status: "want_to_read"}}, headers: auth_headers(users(:member), scopes: ["read:readings"])
    end
    assert_response :forbidden
  end

  test "a write:readings-only token cannot list readings" do
    get api_v1_readings_url, headers: auth_headers(users(:member), scopes: ["write:readings"])
    assert_response :forbidden
  end

  # No new/edit actions exist for this JSON API. /new (a 2-segment path)
  # falls through to the show route with id="new" and 404s via the
  # controller's generic not-found handler; /:id/edit has no matching
  # route at all now that edit is gone, so it 404s at the routing layer
  # before ever reaching the controller. Neither raises the unhandled
  # ActionView::MissingTemplate this used to produce.
  test "GET /new and /:id/edit have no route of their own" do
    get "/api/v1/readings/new", headers: auth_headers(users(:member))
    assert_response :not_found

    get "/api/v1/readings/#{@reading.id}/edit", headers: auth_headers(users(:member))
    assert_response :not_found
  end
end

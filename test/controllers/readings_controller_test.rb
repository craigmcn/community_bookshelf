require "test_helper"

class ReadingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @reading = readings(:one)
  end

  test "guest is redirected to sign in" do
    get readings_url
    assert_redirected_to sign_in_path
  end

  test "member can view their readings" do
    sign_in_as users(:member)
    get readings_url
    assert_response :success
  end

  test "another member can view a reading with a public review" do
    other_member = User.create!(email: "other@example.com", password: User::DEFAULT_PASSWORD)
    sign_in_as other_member
    get reading_url(@reading)
    assert_response :success
  end

  test "reading page renders comments from multiple authors without N+1" do
    other_member = User.create!(email: "other@example.com", password: User::DEFAULT_PASSWORD)
    ReviewComment.create!(user: users(:moderator), reading: @reading, body: "Nice!")
    ReviewComment.create!(user: other_member, reading: @reading, body: "Agreed!")

    sign_in_as users(:admin)
    get reading_url(@reading)

    assert_response :success
    assert_select "p", text: "Nice!"
    assert_select "p", text: "Agreed!"
  end

  test "another member cannot view a reading with a private review" do
    @reading.update!(is_review_public: false)
    other_member = User.create!(email: "other@example.com", password: User::DEFAULT_PASSWORD)
    sign_in_as other_member
    get reading_url(@reading)
    assert_redirected_to root_path
  end

  test "another member cannot view a reading with no review at all" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    other_member = User.create!(email: "other@example.com", password: User::DEFAULT_PASSWORD)
    sign_in_as other_member
    get reading_url(reading)
    assert_redirected_to root_path
  end

  test "moderator can view a reading even with a private review" do
    @reading.update!(is_review_public: false)
    sign_in_as users(:moderator)
    get reading_url(@reading)
    assert_response :success
  end

  test "readings index only shows the current user's readings" do
    Reading.create!(user: users(:admin), book: books(:two), status: :reading)

    sign_in_as users(:member)
    get readings_url

    assert_response :success
    assert_includes @response.body, books(:one).title
    assert_not_includes @response.body, books(:two).title
  end

  test "readings index results are wrapped in a promoted turbo frame" do
    sign_in_as users(:member)
    get readings_url

    assert_response :success
    assert_select "turbo-frame#readings-results[data-turbo-action=advance]"
  end

  test "readings index row links escape the results frame to the top-level page" do
    sign_in_as users(:member)
    get readings_url

    assert_response :success
    assert_select "a[href=?][data-turbo-frame=_top]", book_path(@reading.book)
    assert_select "a[href=?][data-turbo-frame=_top]", edit_reading_path(@reading)
  end

  test "readings index empty-state log-a-reading link escapes the results frame" do
    Reading.unscoped.where(user: users(:member)).destroy_all
    sign_in_as users(:member)

    get readings_url

    assert_response :success
    assert_select "a[href=?][data-turbo-frame=_top]", new_reading_path
  end

  test "readings index searches by book title or author" do
    Reading.create!(user: users(:member), book: books(:two), status: :reading)

    sign_in_as users(:member)
    get readings_url(q: books(:one).title)

    assert_response :success
    assert_includes @response.body, books(:one).title
    assert_not_includes @response.body, books(:two).title
  end

  test "readings index filters by status" do
    Reading.create!(user: users(:member), book: books(:two), status: :finished)

    sign_in_as users(:member)
    get readings_url(status: "finished")

    assert_response :success
    assert_includes @response.body, books(:two).title
    assert_not_includes @response.body, books(:one).title # readings(:one) is want_to_read
  end

  test "readings index filters by rating" do
    Reading.create!(user: users(:member), book: books(:two), status: :finished, rating: :two)

    sign_in_as users(:member)
    get readings_url(rating: "two")

    assert_response :success
    assert_includes @response.body, books(:two).title
    assert_not_includes @response.body, books(:one).title # readings(:one) is rated four
  end

  test "readings index filters by genre tag on the book" do
    books(:one).update!(tag_list: "fantasy")
    Reading.create!(user: users(:member), book: books(:two), status: :reading)

    sign_in_as users(:member)
    get readings_url(tag: "fantasy")

    assert_response :success
    assert_includes @response.body, books(:one).title
    assert_not_includes @response.body, books(:two).title
  end

  test "readings index shows a Clear link and a filtered-not-empty message for an unknown tag" do
    sign_in_as users(:member)
    get readings_url(tag: "does-not-exist")

    assert_response :success
    assert_select "a", text: "Clear"
    assert_includes @response.body, "No readings match those filters."
    assert_not_includes @response.body, "Your shelf is empty."
  end

  test "readings index treats an array or hash search param as no search" do
    sign_in_as users(:member)
    get readings_url(q: ["nothing-matches-this"])

    assert_response :success
    assert_equal [dom_id(readings(:one))], shelf_row_ids

    get readings_url(q: {k: "nothing-matches-this"})
    assert_response :success
    assert_equal [dom_id(readings(:one))], shelf_row_ids
  end

  # A hash param is an unpermitted ActionController::Parameters, which *_path can't serialize (#253).
  test "readings index ignores hash status, rating and sort params" do
    sign_in_as users(:member)

    [{status: {k: "x"}}, {rating: {k: "x"}}, {sort: {k: "x"}}].each do |query|
      get readings_url(query)
      assert_response :success, query.inspect
      assert_equal [dom_id(readings(:one))], shelf_row_ids
    end
  end

  test "readings index keeps a valid status and rating selected and in the tag links" do
    sign_in_as users(:member)
    reading = readings(:one)

    get readings_url(status: reading.status, rating: reading.rating, sort: "title")

    assert_response :success
    assert_select "select[name=status] option[selected][value=?]", reading.status
    assert_select "select[name=rating] option[selected][value=?]", reading.rating
    tag_link = css_select("a[href*='tag=']").first
    assert tag_link, "expected the shelf's tag links to render"
    assert_includes tag_link["href"], "status=#{reading.status}"
    assert_includes tag_link["href"], "rating=#{reading.rating}"
    assert_includes tag_link["href"], "sort=title"
  end

  test "readings index shows the empty-shelf state when only invalid filters are given" do
    Reading.unscoped.where(user: users(:member)).destroy_all
    sign_in_as users(:member)

    get readings_url(status: "bogus", rating: "bogus")

    assert_response :success
    assert_includes @response.body, "Your shelf is empty."
    assert_not_includes @response.body, "No readings match those filters."
    assert_select "a", text: "Clear", count: 0
  end

  test "readings index rating sort puts rated readings before unrated ones" do
    unrated = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    rated = readings(:one) # rated four

    sign_in_as users(:member)
    get readings_url(sort: "rating")

    assert_response :success
    assert_equal [dom_id(rated), dom_id(unrated)], shelf_row_ids
  end

  test "readings index breaks sort ties by newest id, so paging is stable" do
    # Both unrated, so the rating sort ties; without a tiebreaker Postgres returns them in insertion order.
    older = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    newer = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)

    sign_in_as users(:member)
    get readings_url(sort: "rating")

    assert_equal [dom_id(readings(:one)), dom_id(newer), dom_id(older)], shelf_row_ids
  end

  test "readings index browse-by-genre row excludes mood and pace tags" do
    books(:one).update!(tag_list: "fantasy", mood_list: "moody", pace_list: "fast-paced")

    sign_in_as users(:member)
    get readings_url

    assert_response :success
    assert_includes @response.body, "fantasy"
    assert_not_includes @response.body, "moody"
    assert_not_includes @response.body, "fast-paced"
  end

  test "readings index paginates results" do
    26.times do |n|
      book = Book.create!(title: "Extra Book #{n}", author: "Author #{n}", added_by: users(:member))
      Reading.create!(user: users(:member), book: book, status: :want_to_read)
    end

    sign_in_as users(:member)
    get readings_url
    assert_response :success
    assert_select ".pagy-bootstrap"
  end

  test "readings index shows tag-overlap recommendations excluding the user's own shelf" do
    @reading.update!(status: :finished)
    books(:one).update!(tag_list: "fantasy")
    recommended_one = Book.create!(title: "Recommended Read One", author: "Some Author", added_by: users(:member), tag_list: "fantasy")
    recommended_two = Book.create!(title: "Recommended Read Two", author: "Another Author", added_by: users(:admin), tag_list: "fantasy")

    sign_in_as users(:member)
    get readings_url

    assert_response :success
    assert_includes @response.body, "Recommended for You"
    assert_includes @response.body, recommended_one.title
    assert_includes @response.body, recommended_two.title
  end

  test "member can create a reading" do
    sign_in_as users(:member)
    assert_difference "Reading.count" do
      post readings_url, params: {reading: {book_id: books(:two).id, status: :reading}}
    end
    assert_redirected_to reading_url(Reading.last)
  end

  test "member can create a reading with a private review" do
    sign_in_as users(:member)
    assert_difference "Reading.count" do
      post readings_url, params: {reading: {book_id: books(:two).id, status: :reading, review: "Just for me", is_review_public: false}}
    end
    assert_not Reading.last.is_review_public?
  end

  test "member can toggle their review's privacy" do
    sign_in_as users(:member)
    patch reading_url(@reading), params: {reading: {status: @reading.status, book_id: @reading.book_id, is_review_public: false}}
    assert_not @reading.reload.is_review_public?
  end

  test "member can start a re-read of a book they've already read" do
    sign_in_as users(:member)
    # readings(:one) is already a member reading of books(:one); confirm a second,
    # independent reading record for the same user/book pair can be created.
    assert_difference "Reading.count" do
      post readings_url, params: {reading: {book_id: @reading.book_id, status: :want_to_read}}
    end
    new_reading = Reading.last
    assert_redirected_to reading_url(new_reading)
    assert_equal @reading.book_id, new_reading.book_id
    assert_equal users(:member).id, new_reading.user_id
    assert_not_equal @reading.id, new_reading.id
  end

  test "member can start a one-click re-read from a finished reading" do
    @reading.update!(status: :finished)
    sign_in_as users(:member)
    assert_difference "Reading.count" do
      post reread_reading_url(@reading)
    end
    assert_redirected_to readings_url
    assert_equal ["want_to_read", @reading.book_id], [Reading.last.status, Reading.last.book_id]
  end

  test "shelf row offers a re-read only on finished readings" do
    sign_in_as users(:member)
    get readings_url
    assert_select "form[action=?]", reread_reading_path(@reading), count: 0

    @reading.update!(status: :finished)
    get readings_url
    assert_select "form[action=?] button", reread_reading_path(@reading), text: "Start a re-read"
  end

  test "member cannot re-read an unfinished reading" do
    sign_in_as users(:member)
    assert_no_difference "Reading.count" do
      post reread_reading_url(@reading)
    end
  end

  test "moderator cannot start a re-read on someone else's reading" do
    @reading.update!(status: :finished)
    sign_in_as users(:moderator)
    assert_no_difference "Reading.count" do
      post reread_reading_url(@reading)
    end
  end

  test "guest cannot start a re-read" do
    post reread_reading_url(@reading)
    assert_redirected_to sign_in_path
  end

  test "a crafted form with an unknown status or format re-renders instead of raising" do
    sign_in_as users(:member)
    original = @reading.attributes.slice("status", "format")

    [{status: "abandoned"}, {format: "vinyl"}].each do |attrs|
      patch reading_url(@reading), params: {reading: attrs}
      assert_response :unprocessable_content, attrs.inspect
    end
    assert_equal original, @reading.reload.attributes.slice("status", "format")
  end

  test "member can update their own reading" do
    sign_in_as users(:member)
    patch reading_url(@reading), params: {reading: {status: :finished, book_id: @reading.book_id}}
    assert_redirected_to reading_url(@reading)
    assert_equal "finished", @reading.reload.status
  end

  test "member can set tracking fields on their own reading" do
    sign_in_as users(:member)
    patch reading_url(@reading), params: {reading: {
      book_id: @reading.book_id,
      status: :dnf,
      format: :ebook,
      started_on: "2026-01-01",
      finished_on: "2026-01-15",
      progress_percent: 42
    }}
    assert_redirected_to reading_url(@reading)
    @reading.reload
    assert_equal "dnf", @reading.status
    assert_equal "ebook", @reading.format
    assert_equal Date.new(2026, 1, 1), @reading.started_on
    assert_equal Date.new(2026, 1, 15), @reading.finished_on
    assert_equal 42, @reading.progress_percent
  end

  test "moderator can set tracking fields on any reading" do
    sign_in_as users(:moderator)
    patch reading_url(@reading), params: {reading: {book_id: @reading.book_id, status: :reading, progress_percent: 75}}
    assert_redirected_to reading_url(@reading)
    assert_equal 75, @reading.reload.progress_percent
  end

  test "guest cannot update tracking fields" do
    patch reading_url(@reading), params: {reading: {book_id: @reading.book_id, progress_percent: 75}}
    assert_redirected_to sign_in_path
    assert_nil @reading.reload.progress_percent
  end

  test "member can soft-delete their own reading without an audit entry" do
    sign_in_as users(:member)
    assert_no_difference "AuditLog.count" do
      delete reading_url(@reading)
    end
    assert_redirected_to readings_url
    assert_not_nil @reading.reload.deleted_at
  end

  test "member cannot destroy another member's reading" do
    other = Reading.create!(user: users(:moderator), book: books(:two), status: :reading)
    sign_in_as users(:member)
    delete reading_url(other)
    assert_redirected_to root_url
    assert_equal "You are not authorized to perform this action.", flash[:alert]
    assert_nil other.reload.deleted_at
  end

  test "shelf row offers its owner a remove button" do
    sign_in_as users(:member)
    get readings_url
    assert_select "form[action=?] .visually-hidden", reading_path(@reading), text: "Remove reading"
  end

  test "moderator can soft-delete a reading" do
    sign_in_as users(:moderator)
    assert_no_difference "Reading.unscoped.count" do
      delete reading_url(@reading)
    end
    assert_redirected_to readings_url
    assert_not_nil @reading.reload.deleted_at
  end

  test "soft-deleting a reading writes an audit log entry" do
    moderator = users(:moderator)
    sign_in_as moderator

    assert_difference "AuditLog.count", 1 do
      delete reading_url(@reading)
    end

    audit_log = AuditLog.last
    assert_equal moderator, audit_log.actor
    assert_equal "destroy_reading", audit_log.action
    assert_equal @reading.book.title, audit_log.details["book_title"]
  end

  test "guest cannot export readings" do
    get export_readings_url(format: :csv)
    assert_redirected_to sign_in_path
  end

  test "member can export their shelf as CSV" do
    sign_in_as users(:member)
    get export_readings_url(format: :csv)

    assert_response :success
    assert_equal "text/csv", @response.media_type
    assert_match "Title,Author,ISBN", @response.body
    assert_match @reading.book.title, @response.body
  end

  test "export escapes cells a spreadsheet would run as formulas" do
    book = Book.create!(title: '=HYPERLINK("https://example.com")', author: "@evil", isbn: "+1", added_by: users(:admin))
    users(:member).readings.create!(book: book, status: "finished", review: "- a list item")
    tabbed = Book.create!(title: "\rCR", author: "Plain Author", added_by: users(:admin))
    users(:member).readings.create!(book: tabbed, status: "finished", review: "\tTabbed")
    sign_in_as users(:member)

    get export_readings_url(format: :csv)

    row = CSV.parse(@response.body, headers: true).find { it["Author"] == "'@evil" }
    assert_equal %('=HYPERLINK("https://example.com")), row["Title"]
    assert_equal "'- a list item", row["Review"]
    assert_equal "'+1", row["ISBN"]
    tabbed_row = CSV.parse(@response.body, headers: true).find { it["Author"] == "Plain Author" }
    assert_equal ["'\rCR", "'\tTabbed"], tabbed_row.values_at("Title", "Review")
    assert_equal @reading.book.title, CSV.parse(@response.body, headers: true).first["Title"]
  end

  test "a guest's export link isn't stored as the return location" do
    get export_readings_url(format: :csv)
    post session_url, params: {session: {email: users(:member).email, password: "correct-horse-shelf"}}

    assert_redirected_to root_url
  end

  test "a guest's extensionless export URL isn't stored either" do
    get "/readings/export"
    post session_url, params: {session: {email: users(:member).email, password: "correct-horse-shelf"}}

    assert_redirected_to root_url
  end

  test "opening the export after an HTML page clears that page as the return location" do
    get readings_url
    get export_readings_url(format: :csv)
    post session_url, params: {session: {email: users(:member).email, password: "correct-horse-shelf"}}

    assert_redirected_to root_url
  end

  test "a guest's HTML page is still the return location" do
    get readings_url
    post session_url, params: {session: {email: users(:member).email, password: "correct-horse-shelf"}}

    assert_redirected_to readings_url
  end

  private

  def shelf_row_ids
    css_select("tbody tr[id^='reading_']").pluck("id")
  end
end

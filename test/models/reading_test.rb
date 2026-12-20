require "test_helper"

class ReadingTest < ActiveSupport::TestCase
  test "valid with user, book, and status" do
    assert Reading.new(user: users(:member), book: books(:two), status: :want_to_read).valid?
  end

  test "invalid without status" do
    assert_not Reading.new(user: users(:member), book: books(:one)).valid?
  end

  test "is_review_public defaults to true" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    assert reading.is_review_public?
  end

  test "creating a reading records an added_book activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    assert_equal ["added_book"], reading.activities.pluck(:action)
  end

  test "changing status to reading records a started_reading activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :want_to_read)
    reading.update!(status: :reading)
    assert_equal ["added_book", "started_reading"], reading.activities.order(:created_at).pluck(:action)
  end

  test "changing status to finished records a finished_reading activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :reading)
    reading.update!(status: :finished)
    assert_includes reading.activities.pluck(:action), "finished_reading"
  end

  test "adding a public review records a reviewed activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :reading)
    reading.update!(review: "Loved it.")
    assert_includes reading.activities.pluck(:action), "reviewed"
  end

  test "adding a private review does not record a reviewed activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :reading)
    reading.update!(review: "Loved it.", is_review_public: false)
    assert_not_includes reading.activities.pluck(:action), "reviewed"
  end

  test "editing an existing review does not record a second reviewed activity" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :reading)
    reading.update!(review: "Good.")
    reading.update!(review: "Great!")
    assert_equal 1, reading.activities.reviewed.count
  end

  test "soft_delete removes the reading's activities" do
    reading = Reading.create!(user: users(:member), book: books(:two), status: :reading)
    assert reading.activities.any?

    reading.soft_delete
    assert_empty Activity.where(reading_id: reading.id)
  end

  test "valid with dnf status" do
    assert Reading.new(user: users(:member), book: books(:two), status: :dnf).valid?
  end

  test "valid with a format" do
    assert Reading.new(user: users(:member), book: books(:two), status: :reading, format: :audiobook).valid?
  end

  test "valid without a format" do
    assert Reading.new(user: users(:member), book: books(:two), status: :reading, format: nil).valid?
  end

  test "valid with progress_percent between 0 and 100" do
    assert Reading.new(user: users(:member), book: books(:two), status: :reading, progress_percent: 50).valid?
  end

  test "invalid with progress_percent above 100" do
    reading = Reading.new(user: users(:member), book: books(:two), status: :reading, progress_percent: 101)
    assert_not reading.valid?
    assert_includes reading.errors[:progress_percent], "must be less than or equal to 100"
  end

  test "invalid with negative progress_percent" do
    reading = Reading.new(user: users(:member), book: books(:two), status: :reading, progress_percent: -1)
    assert_not reading.valid?
    assert_includes reading.errors[:progress_percent], "must be greater than or equal to 0"
  end

  test "valid when finished_on is on or after started_on" do
    reading = Reading.new(user: users(:member), book: books(:two), status: :finished,
      started_on: Date.new(2026, 1, 1), finished_on: Date.new(2026, 1, 10))
    assert reading.valid?
  end

  test "invalid when finished_on is before started_on" do
    reading = Reading.new(user: users(:member), book: books(:two), status: :finished,
      started_on: Date.new(2026, 1, 10), finished_on: Date.new(2026, 1, 1))
    assert_not reading.valid?
    assert_includes reading.errors[:finished_on], "can't be before the start date"
  end

  test "an unknown enum value or a nil is_review_public is invalid rather than raising" do
    reading = Reading.new(user: users(:member), book: books(:two), status: "reading")
    assert reading.valid?

    {status: "abandoned", rating: "six", format: "vinyl", is_review_public: nil}.each do |attr, value|
      candidate = reading.dup
      candidate.public_send(:"#{attr}=", value)
      assert_not candidate.valid?, attr
      assert candidate.errors[attr].any?, attr
    end
    candidate = reading.dup.tap { it.is_review_public = nil }
    candidate.validate
    assert_includes candidate.errors.full_messages, "Is review public must be true or false"
  end
end

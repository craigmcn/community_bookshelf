class Reading < ApplicationRecord
  belongs_to :user
  belongs_to :book
  has_many :activities, dependent: :destroy
  has_many :review_likes, dependent: :destroy
  has_many :liking_users, through: :review_likes, source: :user
  has_many :review_comments, -> { order(created_at: :asc) }, dependent: :destroy

  default_scope { where(deleted_at: nil) }
  scope :with_deleted, -> { unscoped }
  # The moderation list, shared by the admin page and /api/v1/admin/readings. It doesn't call
  # unscoped itself, so chaining it can't silently drop a caller's filters; callers add with_deleted.
  scope :for_moderation, -> { where.not(review: [nil, ""]).order(updated_at: :desc, id: :desc) }

  # validate: an unknown value from a form or /api/v1 is a validation error, not an ArgumentError 500
  enum :status, {want_to_read: 0, reading: 1, finished: 2, dnf: 3}, validate: {allow_nil: true}
  enum :rating, {one: 1, two: 2, three: 3, four: 4, five: 5}, validate: {allow_nil: true}
  enum :format, {physical: 0, ebook: 1, audiobook: 2}, validate: {allow_nil: true}

  validates :status, presence: true
  # the column is NOT NULL, so a JSON null would otherwise raise on save
  validates :is_review_public, inclusion: {in: [true, false], message: "must be true or false"}
  validates :progress_percent, numericality: {only_integer: true, greater_than_or_equal_to: 0, less_than_or_equal_to: 100}, allow_nil: true
  validate :finished_on_not_before_started_on

  # Set by bulk-creation paths (e.g. GoodreadsImport) to suppress the
  # per-reading activity-feed entries below — importing dozens of
  # already-read books shouldn't blast every follower's feed at once.
  # Badges still award (imports do it once at the end); they reflect genuine reading history.
  attr_accessor :skip_activity_logging
  # Set by bulk imports, which award badges once at the end instead of re-checking every row.
  attr_accessor :skip_badge_awarding

  after_create :record_added_book_activity, unless: :skip_activity_logging
  after_update :record_status_change_activity, if: -> { saved_change_to_status? && !skip_activity_logging }
  after_update :record_review_activity, if: -> { !skip_activity_logging && review.present? && is_review_public? && review_before_last_save.blank? }
  after_save :award_badges, if: -> { !skip_badge_awarding && (saved_change_to_status? || saved_change_to_review?) }

  def self.status_options
    statuses.keys.map { |s| [humanize_status(s), s] }
  end

  def self.humanize_status(status)
    (status == "dnf") ? "DNF" : status.humanize
  end

  def soft_delete
    activities.destroy_all
    review_likes.destroy_all
    review_comments.destroy_all
    update!(deleted_at: Time.current)
  end

  def deleted?
    deleted_at.present?
  end

  def status_label
    self.class.humanize_status(status)
  end

  private

  def record_added_book_activity
    activities.create!(user: user, action: "added_book")
  end

  def record_status_change_activity
    return unless status.in?(%w[reading finished])

    activities.create!(user: user, action: (status == "reading") ? "started_reading" : "finished_reading")
  end

  def record_review_activity
    activities.create!(user: user, action: "reviewed")
  end

  def award_badges
    user.award_badges!
  end

  def finished_on_not_before_started_on
    return if started_on.blank? || finished_on.blank?

    if finished_on < started_on
      errors.add(:finished_on, "can't be before the start date")
    end
  end
end

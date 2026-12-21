module Handbook
  class Page < ApplicationRecord
    include Positioned
    include RoleGated
    include Slugged

    positioned_within :section_id

    belongs_to :section, inverse_of: :pages
    has_many :imports, as: :record, dependent: :nullify
    has_many :entries, -> { ordered }, dependent: :destroy, inverse_of: :page
    has_many :contexts, dependent: :destroy, inverse_of: :page
    has_many :votes, dependent: :destroy, inverse_of: :page

    validates :title, presence: true, length: {maximum: 255}

    # Roles are JSON, which has no containment query that works on every database, and help
    # is small, so the filtering happens in Ruby and the result is a plain id list.
    def self.visible_to(user_roles)
      where(id: includes(:section).select { it.visible_to?(user_roles) }.map(&:id))
    end

    WILSON_Z = 1.96 # 95% confidence

    # The low end of a 95% interval on the helpful share: one vote of one can't top the list,
    # and the score climbs as agreeing votes add up
    def wilson_score
      total = helpful_count + unhelpful_count
      return 0.0 if total.zero?

      share = helpful_count.fdiv(total)
      z2 = WILSON_Z**2
      (share + z2 / (2 * total) - WILSON_Z * Math.sqrt((share * (1 - share) + z2 / (4 * total)) / total)) / (1 + z2 / total)
    end

    def votes_count = helpful_count + unhelpful_count

    # The counters cache the votes, which stay the source of truth: rebuilds them after votes
    # change outside Vote.record! (a console, a cleanup)
    def recount_votes!
      update_columns(helpful_count: votes.where(helpful: true).count, unhelpful_count: votes.where(helpful: false).count)
    end

    # A page inherits its section's restriction, so a member page can't sit in an admin section.
    def visible_to?(user_roles) = section.visible_to?(user_roles) && super
  end
end

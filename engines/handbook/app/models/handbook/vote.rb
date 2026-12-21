module Handbook
  # One vote per signed-in user (voter_id) or anonymous visitor (voter_token) per page. The
  # page's helpful_count and unhelpful_count cache the totals, so home lists need no aggregate.
  class Vote < ApplicationRecord
    belongs_to :page, inverse_of: :votes

    validates :helpful, inclusion: {in: [true, false]}
    validates :voter_token, length: {maximum: 255}
    validate :one_voter

    # Records or changes a voter's vote and moves the page's counters to match. The row lock
    # keeps two concurrent changes from both counting the same old vote.
    def self.record!(page:, helpful:, voter_id: nil, voter_token: nil)
      attempts = 0
      begin
        transaction(requires_new: true) do
          vote = lock.find_or_initialize_by(page: page, voter_id: voter_id, voter_token: voter_token)
          previous = vote.new_record? ? nil : vote.helpful
          if previous != helpful
            vote.update!(helpful: helpful)
            Page.update_counters(page.id, **counter_changes(previous, helpful))
          end
          vote
        end
      rescue ActiveRecord::RecordNotUnique, ActiveRecord::Deadlocked
        # Two first votes raced to insert (MySQL's gap locks make that a deadlock instead); the
        # other one won, so change that one
        ((attempts += 1) == 1) ? retry : raise
      end
    end

    def self.counter_changes(previous, helpful)
      changes = Hash.new(0)
      changes[helpful ? :helpful_count : :unhelpful_count] += 1
      changes[previous ? :helpful_count : :unhelpful_count] -= 1 unless previous.nil?
      changes.reject { |_, change| change.zero? }
    end
    private_class_method :counter_changes

    private

    def one_voter
      errors.add(:base, "needs exactly one of a user or a visitor token") unless voter_id.present? ^ voter_token.present?
    end
  end
end

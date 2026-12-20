module Handbook
  # One vote per signed-in user (voter_id) or anonymous visitor (voter_token) per page; H6.
  class Vote < ApplicationRecord
    belongs_to :page, inverse_of: :votes

    validates :helpful, inclusion: {in: [true, false]}
    validate :one_voter

    private

    def one_voter
      errors.add(:base, "needs exactly one of a user or a visitor token") unless voter_id.present? ^ voter_token.present?
    end
  end
end

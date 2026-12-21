module Handbook
  class Page < ApplicationRecord
    include Positioned
    include RoleGated
    include Slugged

    positioned_within :section_id

    belongs_to :section, inverse_of: :pages
    has_many :entries, -> { ordered }, dependent: :destroy, inverse_of: :page
    has_many :contexts, dependent: :destroy, inverse_of: :page
    has_many :votes, dependent: :destroy, inverse_of: :page

    validates :title, presence: true, length: {maximum: 255}

    # Roles are JSON, which has no containment query that works on every database, and help
    # is small, so the filtering happens in Ruby and the result is a plain id list.
    def self.visible_to(user_roles)
      where(id: includes(:section).select { it.visible_to?(user_roles) }.map(&:id))
    end

    # Who can read the page once its section's roles apply too: nil means everyone, and an empty
    # list means no role at all (only editors), when the section's and page's roles don't overlap.
    def effective_roles
      gates = [section.roles, roles].reject(&:empty?)
      gates.reduce(:&) unless gates.empty?
    end

    # A page inherits its section's restriction, so a member page can't sit in an admin section.
    def visible_to?(user_roles) = section.visible_to?(user_roles) && super
  end
end

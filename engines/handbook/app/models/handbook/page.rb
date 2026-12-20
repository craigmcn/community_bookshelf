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

    # A page inherits its section's restriction, so a member page can't sit in an admin section.
    def visible_to?(user_roles) = section.visible_to?(user_roles) && super
  end
end

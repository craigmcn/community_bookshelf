module Handbook
  class Section < ApplicationRecord
    include Positioned
    include RoleGated
    include Slugged

    has_many :imports, as: :record, dependent: :nullify
    has_many :pages, -> { ordered }, dependent: :destroy, inverse_of: :section

    validates :title, presence: true, length: {maximum: 255}
  end
end

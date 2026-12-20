module Handbook
  # Maps an app path pattern (/books/:id) to a help page; filled in from a pasted URL in H4.
  class Context < ApplicationRecord
    belongs_to :page, inverse_of: :contexts

    validates :pattern, presence: true, length: {maximum: 255}, uniqueness: {scope: :page_id}
  end
end

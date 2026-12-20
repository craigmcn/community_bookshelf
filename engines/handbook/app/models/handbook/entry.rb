module Handbook
  class Entry < ApplicationRecord
    include Positioned
    include Slugged

    positioned_within :page_id

    belongs_to :page, inverse_of: :entries
    has_rich_text :body

    validates :title, presence: true, length: {maximum: 255}

    # Plain text for search (H7), so every database adapter indexes the same words
    before_save { self.search_text = body.to_plain_text }

    def anchor = to_param
  end
end

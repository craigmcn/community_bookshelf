module Handbook
  class Entry < ApplicationRecord
    include Positioned
    include Slugged

    positioned_within :page_id

    belongs_to :page, inverse_of: :entries
    has_many :imports, as: :record, dependent: :nullify
    has_rich_text :body

    validates :title, presence: true, length: {maximum: 255}

    # Plain text for search (H7), so every database adapter indexes the same words. Reading
    # rich_text_body, not body, avoids building an empty rich-text row for a bodiless entry.
    before_save { self.search_text = rich_text_body&.to_plain_text.to_s }

    # id only: a browser matches a #fragment exactly, so a title in it breaks links on rename
    def anchor = "entry-#{id}"
  end
end

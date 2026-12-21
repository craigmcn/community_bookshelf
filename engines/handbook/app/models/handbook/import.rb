module Handbook
  # Ties a key from db/help (section/page/entry, from the file's titles or explicit keys) to
  # the record it imported. record is nil once that record is deleted in the app.
  class Import < ApplicationRecord
    belongs_to :record, polymorphic: true, optional: true

    validates :key, presence: true, length: {maximum: 255}, uniqueness: true
  end
end

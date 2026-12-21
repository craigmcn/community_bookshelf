module Handbook
  # Ties a db/help key to the record it imported. A nil record_id marks one deleted in the app,
  # so the next import leaves it deleted; digest is the record as last imported.
  class Import < ApplicationRecord
    belongs_to :record, polymorphic: true, optional: true

    validates :key, presence: true, length: {maximum: 255}, uniqueness: true
  end
end

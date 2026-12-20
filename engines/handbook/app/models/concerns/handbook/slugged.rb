module Handbook
  # "12-signing-in": find casts to the leading integer, so a link survives a renamed title.
  module Slugged
    def to_param = persisted? ? [id, title.to_s.parameterize.presence].compact.join("-") : nil
  end
end

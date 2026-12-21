module Handbook
  module SearchHelper
    # [text, matched] pieces, for handbook/searches/_highlight to wrap the matches in <mark>
    def handbook_highlight_parts(text, pattern)
      return [[text, false]] if pattern.nil?

      text.split(/(#{pattern})/).each_with_index.filter_map { |part, i| [part, i.odd?] unless part.empty? }
    end
  end
end

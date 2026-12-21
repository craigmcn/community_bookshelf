module Handbook
  # Finds the entries that match a parsed query, among the pages the caller says the visitor
  # may read, and groups them by page. Each entry is searched with its page's and section's
  # titles, so "+clubs +spoilers" finds an entry about spoilers on the Book clubs page.
  module Search
    PAGE_LIMIT = 20
    ENTRIES_PER_PAGE = 3
    # Entries ranked before grouping: enough to fill PAGE_LIMIT pages in all but odd cases
    ENTRY_LIMIT = 200

    Result = Data.define(:page, :entries)

    def self.adapter
      case Handbook.config.search
      when :postgres then PostgresAdapter
      when :like then LikeAdapter
      else Entry.connection.adapter_name.match?(/postg/i) ? PostgresAdapter : LikeAdapter
      end
    end

    # pages: a relation of the pages the visitor may read. Filtering before matching keeps
    # restricted titles and text out of the results and their snippets.
    def self.call(query, pages:)
      return [] if query.blank?

      candidates = Entry.joins(page: :section).where(page_id: pages.select(:id))
      ranks = adapter.new(query).ranks(candidates, limit: ENTRY_LIMIT)
      entries = Entry.where(id: ranks.keys).includes(page: :section).to_a
      # Highest rank first; ties keep the outline's order
      entries.sort_by! { [-ranks[it.id], it.page.section.position, it.page.position, it.position] }

      entries.group_by(&:page).first(PAGE_LIMIT).map do |page, page_entries|
        Result.new(page:, entries: page_entries.first(ENTRIES_PER_PAGE))
      end
    end

    # A snippet of text around the first match, cut at word boundaries
    def self.excerpt(text, pattern, length: 200)
      text = text.to_s.squish
      return text if text.length <= length

      match = (pattern && text =~ pattern).to_i
      start = [match - length / 4, 0].max
      # Start at a word, unless that would skip past the match (one inside a long URL, say)
      space = text.index(" ", start) if start.positive?
      start = space + 1 if space && space < match
      snippet = text[start, length]
      cut = start + length < text.length
      snippet = snippet.sub(/\s+\S*\z/, "") if cut
      "#{"…" if start.positive?}#{snippet}#{"…" if cut}"
    end
  end
end

require "handbook/search/postgres_adapter"
require "handbook/search/like_adapter"

module Handbook
  module Search
    # Plain LIKE matching, for any database: a term matches anywhere in a word ("pass" finds
    # "password") but there's no stemming, and ranking happens in Ruby by where terms appear.
    class LikeAdapter
      # A term found in each column scores its weight: a page title beats body text
      COLUMNS = {
        %i[handbook_sections title] => 0.5, %i[handbook_pages title] => 4,
        %i[handbook_entries title] => 2, %i[handbook_entries search_text] => 1
      }.freeze
      # Not a backslash: MySQL reads one inside a string literal as an escape of its own
      ESCAPE = "!"

      def initialize(query)
        @query = query
      end

      def ranks(entries, limit:)
        positive = @query.required.any? ? @query.required.map { matches(it) }.reduce(:and) : @query.optional.map { matches(it) }.reduce(:or)
        condition = @query.excluded.reduce(positive) { |all, term| all.and(matches(term).not) }

        rows = entries.where(condition).pluck(:id, *columns)
        rows.map { |id, *texts| [id, score(texts)] }.sort_by { |id, score| [-score, id] }.first(limit).to_h
      end

      private

      # Any column contains the term, case-insensitively and with % and _ taken literally
      def matches(term)
        pattern = lower(Arel::Nodes.build_quoted("%#{ActiveRecord::Base.sanitize_sql_like(term.text, ESCAPE)}%"))
        Arel::Nodes::Grouping.new(columns.map { lower(it).matches(pattern, ESCAPE, true) }.reduce(:or))
      end

      def columns
        @columns ||= COLUMNS.keys.map do |table, column|
          Arel::Nodes::NamedFunction.new("coalesce", [Arel::Table.new(table)[column], Arel::Nodes.build_quoted("")])
        end
      end

      def lower(node) = Arel::Nodes::NamedFunction.new("lower", [node])

      def score(texts)
        texts = texts.map(&:downcase)
        @query.positive.sum do |term|
          needle = term.text.downcase
          texts.zip(COLUMNS.values).sum { |text, weight| text.include?(needle) ? weight : 0 }
        end
      end
    end
  end
end

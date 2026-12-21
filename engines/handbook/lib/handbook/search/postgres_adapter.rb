module Handbook
  module Search
    # Postgres full-text search: English stemming (a search for "club" finds "clubs"),
    # phrases with phraseto_tsquery, and ts_rank weighting page titles over entry text.
    # The vector is built per query rather than indexed, since it spans three tables and
    # help is small enough to scan; see the README.
    class PostgresAdapter
      CONFIG = "english"
      def initialize(query)
        @query = query
      end

      # {entry id => rank}, for entries joined to their page and section
      def ranks(entries, limit:)
        rank = function("ts_rank", document, tsquery(@query.positive, "||"))
        # Grouped, since Postgres gives @@, && and || the same precedence
        matched = Arel::Nodes::InfixOperation.new("@@", Arel::Nodes::Grouping.new(document), Arel::Nodes::Grouping.new(filter))
        entries.where(matched.and(function("numnode", positive).gt(0)))
          .order(rank.desc, :id)
          .limit(limit)
          .pluck(:id, rank)
          .to_h
      end

      private

      # Required terms filter and optional ones only rank, unless nothing is required. Stop
      # words make an empty tsquery, so ranks also checks this has words: else "the -club"
      # would reduce to !!club and match nearly everything.
      def positive
        @positive ||= @query.required.any? ? tsquery(@query.required, "&&") : tsquery(@query.optional, "||")
      end

      def filter
        return positive if @query.excluded.empty?

        Arel::Nodes::InfixOperation.new("&&", positive,
          Arel::Nodes::UnaryOperation.new("!!", tsquery(@query.excluded, "||")))
      end

      # Each term is a quoted argument to its own tsquery function, so nothing typed is syntax
      def tsquery(terms, operator)
        terms.map { function(it.phrase ? "phraseto_tsquery" : "plainto_tsquery", quoted(CONFIG), quoted(it.text)) }
          .reduce { |left, right| Arel::Nodes::Grouping.new(Arel::Nodes::InfixOperation.new(operator, left, right)) }
      end

      def document
        weighted = {"A" => Page.arel_table[:title], "B" => Entry.arel_table[:title],
                    "C" => Entry.arel_table[:search_text], "D" => Section.arel_table[:title]}
        @document ||= weighted.map do |weight, column|
          text = function("coalesce", column, quoted(""))
          function("setweight", function("to_tsvector", quoted(CONFIG), text), quoted(weight))
        end.reduce { |left, right| Arel::Nodes::InfixOperation.new("||", left, right) }
      end

      def function(name, *args) = Arel::Nodes::NamedFunction.new(name, args)

      def quoted(value) = Arel::Nodes.build_quoted(value)
    end
  end
end

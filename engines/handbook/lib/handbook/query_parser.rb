module Handbook
  # Reads a search box's `"exact phrase" +must -mustnt other` into terms the search adapters
  # run. A sign applies to the word or phrase after it; unsigned terms are optional, so they
  # match when nothing is required and otherwise only rank.
  class QueryParser
    # Bounds the work a single search can ask of the database
    MAX_LENGTH = 200
    MAX_TERMS = 10

    TOKEN = /([+-]?)(?:"([^"]*)"?|(\S+))/
    EDGE = /\A[^\p{L}\p{N}]+|[^\p{L}\p{N}]+\z/

    Term = Data.define(:text, :phrase)

    Query = Data.define(:required, :optional, :excluded) do
      def positive = required + optional

      def blank? = positive.empty?

      # Matches what the visitor looked for in a snippet: whole words that start with each
      # word, less an -s/-es/-ed/-ing/-e ending when four letters remain (roughly what Postgres
      # stems, without "speed" marking "special"), and phrases across whitespace or punctuation,
      # which Postgres skips too. nil when there's nothing to highlight.
      def highlight_pattern
        return if blank?

        parts = positive.map do |term|
          if term.phrase
            term.text.split.map { Regexp.escape(it) }.join("[^\\p{L}\\p{N}]+")
          else
            "#{Regexp.escape(term.text.sub(/(?<=....)(?:ing|ed|es|e|s)\z/i, ""))}[\\p{L}\\p{N}]*"
          end
        end
        /(?<![\p{L}\p{N}])(?:#{parts.sort_by(&:length).reverse.join("|")})/i
      end
    end

    def self.parse(input)
      terms = {required: [], optional: [], excluded: []}
      seen = Set.new

      input.to_s.first(MAX_LENGTH).scan(TOKEN) do |sign, quoted, word|
        break if seen.size >= MAX_TERMS

        text = (quoted || word.delete('"')).squish.gsub(EDGE, "")
        next if text.empty?

        kind = {"+" => :required, "-" => :excluded}.fetch(sign, :optional)
        key = [kind, text.downcase]
        next unless seen.add?(key)

        terms[kind] << Term.new(text:, phrase: text.include?(" "))
      end

      required = terms[:required].map { it.text.downcase }
      Query.new(
        required: terms[:required],
        optional: terms[:optional].reject { required.include?(it.text.downcase) },
        excluded: terms[:excluded]
      )
    end
  end
end

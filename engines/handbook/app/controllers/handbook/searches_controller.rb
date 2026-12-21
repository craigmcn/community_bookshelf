module Handbook
  # GET /search?q=: entries matching the query on pages the visitor may read, grouped by page.
  # An empty or excluded-only query finds nothing rather than failing, since an empty search
  # box is a normal state for a client.
  class SearchesController < ApplicationController
    helper SearchHelper

    def show
      # Only what the parser reads, so the title and "No help matches" echo what was searched
      @q = params[:q].is_a?(String) ? params[:q].strip.first(QueryParser::MAX_LENGTH) : ""
      @query = QueryParser.parse(@q)
      @highlight = @query.highlight_pattern
      @results = Search.call(@query, pages: visible_pages)

      respond_to do |format|
        format.html
        format.json { render json: {query: @q, results: @results.map { result_json(it) }} }
      end
    end

    private

    def result_json(result)
      page = result.page
      {
        id: page.id, title: page.title, section: page.section.title, path: page_path(page),
        entries: result.entries.map do |entry|
          snippet = Search.excerpt(entry.search_text, @highlight)
          {
            id: entry.id, title: entry.title, path: page_path(page, anchor: entry.anchor), snippet:,
            snippet_html: render_to_string(partial: "highlight", formats: [:html], locals: {text: snippet, pattern: @highlight})
          }
        end
      }
    end
  end
end

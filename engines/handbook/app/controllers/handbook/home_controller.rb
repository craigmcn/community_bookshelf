module Handbook
  # The help index: every section with at least one page the visitor may read, and the most
  # viewed and most helpful of those pages. H7 adds the search box.
  class HomeController < ApplicationController
    TOP = 5

    def index
      pages = visible_pages.ordered.to_a
      @sections = Section.ordered.where(id: pages.map(&:section_id)).to_a
      @pages_by_section = pages.group_by(&:section_id)
      # Built from the visible pages only, so a restricted title never reaches either list
      @most_viewed = pages.select { it.views_count.positive? }.sort_by { [-it.views_count, it.id] }.first(TOP)
      @most_helpful = pages.select { it.helpful_count.positive? }.sort_by { [-it.wilson_score, it.id] }.first(TOP)

      respond_to do |format|
        format.html
        format.json do
          render json: {
            can_edit: help_editor?,
            most_viewed: @most_viewed.map { page_summary(it) },
            most_helpful: @most_helpful.map { page_summary(it) },
            sections: @sections.map do |section|
              {id: section.id, title: section.title, pages: @pages_by_section[section.id].map { page_summary(it) }}
            end
          }
        end
      end
    end

    private

    def page_summary(page) = {id: page.id, title: page.title, path: page_path(page)}
  end
end

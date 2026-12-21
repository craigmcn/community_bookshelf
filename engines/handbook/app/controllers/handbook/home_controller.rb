module Handbook
  # The help index: every section with at least one page the visitor may read. H6 adds the
  # most-viewed and most-helpful lists, H7 the search box.
  class HomeController < ApplicationController
    def index
      pages = visible_pages.ordered.to_a
      @sections = Section.ordered.where(id: pages.map(&:section_id)).to_a
      @pages_by_section = pages.group_by(&:section_id)

      respond_to do |format|
        format.html
        format.json do
          render json: {
            can_edit: help_editor?,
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

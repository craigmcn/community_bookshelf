module Handbook
  class SectionsController < ApplicationController
    include Concerns::Editing

    before_action :set_section, only: [:edit, :update, :destroy, :move]

    # The editor's outline: every section, page and entry, whatever their roles
    def index
      @sections = Section.ordered.includes(pages: :entries)
      respond_to do |format|
        format.html
        format.json do
          # Contexts only here: the HTML outline doesn't show them, and Bullet flags an unused load
          @sections = @sections.includes(pages: :contexts)
          render json: {
            available_roles: Handbook.config.available_roles,
            sections: @sections.map do |section|
              section_json(section).merge(pages: section.pages.map do |page|
                editor_page_json(page).merge(entries: page.entries.map { entry_json(it) })
              end)
            end
          }
        end
      end
    end

    def new
      @section = Section.new
    end

    def create
      @section = Section.new(section_params)
      respond_to_save(@section, saved: @section.save, json: -> { section_json(@section) }, status: :created, form: :new) do
        redirect_to sections_path(anchor: dom_id(@section)), notice: "Section added."
      end
    end

    def edit
    end

    def update
      respond_to_save(@section, saved: @section.update(section_params), json: -> { section_json(@section) }, form: :edit) do
        redirect_to sections_path(anchor: dom_id(@section)), notice: "Section saved."
      end
    end

    def destroy
      @section.destroy!
      respond_to_destroy { redirect_to sections_path, notice: "Section deleted, with its pages." }
    end

    def move = move_record(@section, anchor: dom_id(@section))

    private

    def set_section = @section = Section.find(params[:id])

    def section_params = params.expect(section: [:title, roles: []])
  end
end

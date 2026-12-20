module Handbook
  class SectionsController < ApplicationController
    include Concerns::Editing

    before_action :set_section, only: [:edit, :update, :destroy, :move]

    # The editor's outline: every section, page and entry, whatever their roles
    def index
      @sections = Section.ordered.includes(pages: :entries)
    end

    def new
      @section = Section.new
    end

    def create
      @section = Section.new(section_params)
      if @section.save
        redirect_to sections_path(anchor: dom_id(@section)), notice: "Section added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @section.update(section_params)
        redirect_to sections_path(anchor: dom_id(@section)), notice: "Section saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @section.destroy!
      redirect_to sections_path, notice: "Section deleted, with its pages."
    end

    def move = move_record(@section, anchor: dom_id(@section))

    private

    def set_section = @section = Section.find(params[:id])

    def section_params = params.expect(section: [:title, roles: []])
  end
end

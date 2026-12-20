module Handbook
  class PagesController < ApplicationController
    include Concerns::Editing

    before_action :set_page, only: [:edit, :update, :destroy, :move]

    def new
      @page = Section.find(params[:section_id]).pages.build
    end

    def create
      @page = Section.find(params[:section_id]).pages.build(params.expect(page: [:title, roles: []]))
      if @page.save
        redirect_to sections_path(anchor: dom_id(@page)), notice: "Page added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    # section_id moves a page to another section, where it goes last; create takes it from the URL
    def update
      if @page.update(params.expect(page: [:title, :section_id, roles: []]))
        redirect_to sections_path(anchor: dom_id(@page)), notice: "Page saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @page.destroy!
      redirect_to sections_path(anchor: dom_id(@page.section)), notice: "Page deleted, with its entries."
    end

    def move = move_record(@page, anchor: dom_id(@page))

    private

    def set_page = @page = Page.find(params[:id])
  end
end

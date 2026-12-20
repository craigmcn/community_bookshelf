module Handbook
  class EntriesController < ApplicationController
    include Concerns::Editing

    before_action :set_entry, only: [:edit, :update, :destroy, :move]

    def new
      @entry = Page.find(params[:page_id]).entries.build
    end

    def create
      @entry = Page.find(params[:page_id]).entries.build(entry_params)
      if @entry.save
        redirect_to sections_path(anchor: dom_id(@entry)), notice: "Entry added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @entry.update(entry_params)
        redirect_to sections_path(anchor: dom_id(@entry)), notice: "Entry saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @entry.destroy!
      redirect_to sections_path(anchor: dom_id(@entry.page)), notice: "Entry deleted."
    end

    def move = move_record(@entry, anchor: dom_id(@entry))

    private

    def set_entry = @entry = Entry.find(params[:id])

    def entry_params = params.expect(entry: [:title, :body])
  end
end

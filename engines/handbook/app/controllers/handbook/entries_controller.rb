module Handbook
  class EntriesController < ApplicationController
    include Concerns::Editing

    before_action :set_entry, only: [:edit, :update, :destroy, :move]

    # Content changes land on the page in edit mode, where the result shows; moves stay in the outline
    def new
      @entry = Page.find(params[:page_id]).entries.build
    end

    def create
      @entry = Page.find(params[:page_id]).entries.build(entry_params)
      if @entry.save
        redirect_to page_path(@entry.page, edit: 1, anchor: @entry.anchor), notice: "Entry added."
      else
        render :new, status: :unprocessable_content
      end
    end

    def edit
    end

    def update
      if @entry.update(entry_params)
        redirect_to page_path(@entry.page, edit: 1, anchor: @entry.anchor), notice: "Entry saved."
      else
        render :edit, status: :unprocessable_content
      end
    end

    def destroy
      @entry.destroy!
      redirect_to page_path(@entry.page, edit: 1), notice: "Entry deleted."
    end

    def move = move_record(@entry, anchor: dom_id(@entry))

    private

    def set_entry = @entry = Entry.find(params[:id])

    def entry_params = params.expect(entry: [:title, :body])
  end
end

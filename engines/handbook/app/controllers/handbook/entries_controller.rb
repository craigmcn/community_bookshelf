module Handbook
  class EntriesController < ApplicationController
    include Concerns::Editing

    before_action :set_entry, only: [:show, :edit, :update, :destroy, :move]

    # Content changes land on the page in edit mode, where the result shows; moves stay in the outline
    # For JSON editors, which need the editable body; a browser goes to the entry on its page
    def show
      respond_to do |format|
        format.html { redirect_to page_path(@entry.page, edit: 1, anchor: @entry.anchor) }
        format.json { render json: entry_json(@entry, body: true) }
      end
    end

    def new
      @entry = Page.find(params[:page_id]).entries.build
    end

    def create
      @entry = Page.find(params[:page_id]).entries.build(entry_params)
      respond_to_save(@entry, saved: @entry.save, json: -> { entry_json(@entry, body: true) }, status: :created, form: :new) do
        redirect_to page_path(@entry.page, edit: 1, anchor: @entry.anchor), notice: "Entry added."
      end
    end

    def edit
    end

    def update
      respond_to_save(@entry, saved: @entry.update(entry_params), json: -> { entry_json(@entry, body: true) }, form: :edit) do
        redirect_to page_path(@entry.page, edit: 1, anchor: @entry.anchor), notice: "Entry saved."
      end
    end

    def destroy
      @entry.destroy!
      respond_to_destroy { redirect_to page_path(@entry.page, edit: 1), notice: "Entry deleted." }
    end

    def move = move_record(@entry, anchor: dom_id(@entry))

    private

    def set_entry = @entry = Entry.find(params[:id])

    def entry_params = params.expect(entry: [:title, :body])
  end
end

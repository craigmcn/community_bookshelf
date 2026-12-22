module Handbook
  class PagesController < ApplicationController
    include Concerns::Editing
    include Concerns::Voting
    include Concerns::ViewCounting

    # Reading a page is public; every other action here edits
    skip_before_action :require_help_editor!, only: [:show, :panel]
    before_action :set_page, only: [:edit, :update, :destroy, :move]

    # A page the visitor's roles can't see is a 404, so its title doesn't leak
    def show
      @page = visible_pages.includes(:section).find_by(id: params[:id].to_i)
      return page_not_found unless @page

      @entries = @page.entries.with_rich_text_body.to_a
      count_view(@page)

      respond_to do |format|
        format.html
        format.json { render json: page_json }
      end
    end

    # The page's entries for the help panel's Turbo Frame; opened any other way, the page itself
    def panel
      # The header, not turbo-rails' helper, which the engine doesn't depend on
      return redirect_to(page_path(params[:id])) if request.headers["Turbo-Frame"].blank?

      @page = visible_pages.find_by(id: params[:id].to_i)
      # Hidden or deleted since the app page rendered: say so in the frame, not Turbo's "Content missing"
      return render(:panel_unavailable, layout: false, status: :not_found) unless @page

      @entries = @page.entries.with_rich_text_body.to_a
      count_view(@page)
      render layout: false
    end

    def new
      @page = Section.find(params[:section_id]).pages.build
    end

    def create
      @page = Section.find(params[:section_id]).pages.build(params.expect(page: [:title, roles: []]))
      respond_to_save(@page, saved: @page.save, json: -> { editor_page_json(@page) }, status: :created, form: :new) do
        redirect_to page_path(@page, edit: 1), notice: "Page added."
      end
    end

    def edit
    end

    # section_id moves a page to another section, where it goes last; create takes it from the URL
    def update
      saved = @page.update(params.expect(page: [:title, :section_id, roles: []]))
      respond_to_save(@page, saved:, json: -> { editor_page_json(@page) }, form: :edit) do
        redirect_to page_path(@page, edit: 1), notice: "Page saved."
      end
    end

    def destroy
      @page.destroy!
      respond_to_destroy { redirect_to sections_path(anchor: dom_id(@page.section)), notice: "Page deleted, with its entries." }
    end

    def move = move_record(@page, anchor: dom_id(@page))

    private

    def set_page = @page = Page.find(params[:id])

    # The same answer for a missing page and a hidden one, so neither confirms the page exists
    def page_not_found
      respond_to do |format|
        format.html { render :not_found, status: :not_found }
        format.json { render json: {error: "Not found"}, status: :not_found }
      end
    end

    def page_json
      {
        id: @page.id,
        title: @page.title,
        path: page_path(@page),
        can_edit: help_editor?,
        vote: current_vote(@page)&.helpful,
        # Votes need it, and a signed-out client has nowhere else to get one
        csrf_token: form_authenticity_token,
        section: {id: @page.section.id, title: @page.section.title},
        entries: @entries.map do |entry|
          {id: entry.id, title: entry.title, anchor: entry.anchor, body_html: entry.rich_text_body.to_s}
        end
      }
    end
  end
end

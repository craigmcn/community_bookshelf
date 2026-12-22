module Handbook
  class ContextsController < ApplicationController
    include Concerns::Editing

    # Looking up the help for an app page is public; adding and removing links edits
    skip_before_action :require_help_editor!, only: :lookup

    # GET /context?url=: the help pages for an app URL, for the help panel and for API hosts
    def lookup
      url = params[:url].is_a?(String) ? params[:url] : nil
      return lookup_error("Give the app page as ?url=") if url.blank?

      @url = url
      @pages = ContextResolver.new(roles: help_roles, editor: help_editor?).pages(path: url).to_a
      respond_to do |format|
        format.html
        format.json { render json: {pages: @pages.map { {id: it.id, title: it.title, path: page_path(it)} }} }
      end
    end

    # Takes a pasted URL and stores its route's pattern, so /books/12 covers every book
    def create
      @page = Page.find(params[:page_id])
      url = params.expect(context: [:url])[:url]
      route = RouteRecognizer.call(url.is_a?(String) ? url : "")
      return context_not_saved(["That isn't a page in this app."]) unless route

      context = @page.contexts.build(route.to_h)
      return context_not_saved(context.errors.full_messages, pattern: context.pattern) unless context.save

      respond_to do |format|
        format.html { redirect_to edit_page_path(@page, anchor: "contexts"), notice: "This page now shows on #{context.pattern}." }
        format.json { render json: context_json(context), status: :created }
      end
    end

    def destroy
      context = Context.find(params[:id])
      context.destroy!
      respond_to_destroy { redirect_to edit_page_path(context.page, anchor: "contexts"), notice: "Removed #{context.pattern}." }
    end

    private

    # The edit form shows the problem above the list; JSON gets the API's validation shape
    def context_not_saved(messages, pattern: nil)
      respond_to do |format|
        format.html do
          alert = pattern ? "#{pattern}: #{messages.to_sentence}." : messages.to_sentence
          redirect_to edit_page_path(@page, anchor: "contexts"), alert: alert
        end
        format.json { render json: {errors: messages}, status: :unprocessable_content }
      end
    end

    def lookup_error(message)
      respond_to do |format|
        format.html { render plain: message, status: :bad_request }
        format.json { render json: {error: message}, status: :bad_request }
      end
    end
  end
end

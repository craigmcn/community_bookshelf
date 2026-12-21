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
      route = RouteRecognizer.call(params.dig(:context, :url).to_s)
      unless route
        return redirect_to edit_page_path(@page, anchor: "contexts"), alert: "That isn't a page in this app."
      end

      context = @page.contexts.build(route.to_h)
      if context.save
        redirect_to edit_page_path(@page, anchor: "contexts"), notice: "This page now shows on #{context.pattern}."
      else
        redirect_to edit_page_path(@page, anchor: "contexts"), alert: "#{context.pattern}: #{context.errors.full_messages.to_sentence}."
      end
    end

    def destroy
      context = Context.find(params[:id])
      context.destroy!
      redirect_to edit_page_path(context.page, anchor: "contexts"), notice: "Removed #{context.pattern}."
    end

    private

    def lookup_error(message)
      respond_to do |format|
        format.html { render plain: message, status: :bad_request }
        format.json { render json: {error: message}, status: :bad_request }
      end
    end
  end
end

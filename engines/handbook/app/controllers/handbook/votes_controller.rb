module Handbook
  # "Was this page helpful?": anyone who may read a page can vote on it, and change their vote
  class VotesController < ApplicationController
    include Concerns::Voting

    # Clearing the cookie gives a visitor a fresh vote, so cap how fast one address can vote
    rate_limit to: 20, within: 1.minute, only: :create,
      with: -> { render_error("Too many votes. Try again in a minute.", :too_many_requests) }

    def create
      page = visible_pages.find_by(id: params[:page_id].to_i)
      return render_error("Not found", :not_found) unless page

      helpful = {"true" => true, "1" => true, "false" => false, "0" => false}[params[:helpful].to_s]
      return render_error("Give helpful as true or false", :bad_request) if helpful.nil?

      vote = Vote.record!(page: page, helpful: helpful, **current_voter(create: true))
      flash[:handbook_voted] = page.id if request.format.html?
      respond_to do |format|
        # From the help panel, the panel's frame comes back with the vote in place
        format.html { redirect_to frame_request? ? panel_page_path(page) : page_path(page, anchor: "handbook-vote"), status: :see_other }
        format.json { render json: {vote: vote.helpful}, status: :created }
      end
    end

    private

    def frame_request? = request.headers["Turbo-Frame"].present?

    # Inside the panel's frame, the answer is the panel again (a redirect elsewhere would load a
    # page with no such frame), with the message in the vote box
    def render_error(message, status)
      respond_to do |format|
        format.html do
          if !frame_request?
            redirect_back_or_to root_path, alert: message, status: :see_other
          elsif status == :not_found
            render "handbook/pages/panel_unavailable", layout: false, status: :not_found
          else
            flash[:handbook_vote_alert] = message
            redirect_to panel_page_path(params[:page_id].to_i), status: :see_other
          end
        end
        format.json { render json: {error: message}, status: status }
      end
    end
  end
end

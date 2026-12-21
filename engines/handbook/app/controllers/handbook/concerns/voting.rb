module Handbook
  module Concerns
    # Who is voting: the signed-in user's voter_id, else an anonymous token kept in a signed
    # cookie. The cookie is only set by a vote, so readers who never vote get none.
    module Voting
      extend ActiveSupport::Concern

      VOTER_COOKIE = :handbook_voter

      included do
        helper_method :current_vote
      end

      private

      def current_voter(create: false)
        if (voter_id = Handbook.config.voter_id_for(help_user))
          return {voter_id: voter_id}
        end

        token = cookies.signed[VOTER_COOKIE]
        if token.blank? && create
          token = SecureRandom.urlsafe_base64(24)
          cookies.signed.permanent[VOTER_COOKIE] = {value: token, httponly: true, same_site: :lax, secure: request.ssl?}
        end
        {voter_token: token} if token.present?
      end

      def current_vote(page)
        @current_votes ||= {}
        return @current_votes[page.id] if @current_votes.key?(page.id)

        voter = current_voter
        @current_votes[page.id] = voter && page.votes.find_by(voter)
      end
    end
  end
end

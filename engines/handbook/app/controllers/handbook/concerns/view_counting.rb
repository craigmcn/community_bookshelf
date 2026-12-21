module Handbook
  module Concerns
    # Counts a read of a page, skipping what config.count_views rules out (editors and bots by
    # default), prefetches, and a reader coming back to the same page within VIEW_WINDOW.
    module ViewCounting
      extend ActiveSupport::Concern

      VIEW_WINDOW = 30.minutes
      # Page ids and when each was last counted, kept short since a cookie session holds 4KB
      MAX_REMEMBERED = 20

      private

      def count_view(page)
        return unless request.get? && !prefetch? && Handbook.config.count_view?(help_user, request)
        return if recently_viewed?(page)

        Page.update_counters(page.id, views_count: 1)
      end

      # Turbo sends X-Sec-Purpose, browsers Sec-Purpose (or the older Purpose)
      def prefetch?
        %w[Sec-Purpose X-Sec-Purpose Purpose].any? { request.headers[it].to_s.include?("prefetch") }
      end

      # An API-only host has no session; its views can't be deduplicated, so each one counts
      def recently_viewed?(page)
        return false unless request.session.enabled?

        now = Time.current.to_i
        seen = (session[:handbook_views] || {}).select { |_, at| at.to_i > now - VIEW_WINDOW.to_i }
        recent = seen.key?(page.id.to_s)
        seen[page.id.to_s] = now unless recent
        session[:handbook_views] = seen.sort_by { |_, at| -at.to_i }.first(MAX_REMEMBERED).to_h
        recent
      end
    end
  end
end

module Handbook
  # The help pages for an app page, filtered to what the reader may see and in outline order.
  class ContextResolver
    def initialize(roles:, editor: false)
      @roles = roles
      @editor = editor
    end

    # controller_path and action_name come from the current request when there is one; without
    # them (a JSON lookup) the path is recognized here if the host's routes know it.
    def pages(path:, controller_path: nil, action_name: nil)
      path = RouteRecognizer.normalize(path)
      return [] unless path

      if controller_path.nil? && (route = RouteRecognizer.call(path))
        controller_path, action_name = route.controller_path, route.action_name
      end
      page_ids = Context.for_route(controller_path, action_name).pluck(:page_id) | best_pattern_matches(path).map(&:page_id)
      return [] if page_ids.empty?

      # Only the matched pages are loaded and role-checked, since this runs on every request
      candidates = Page.where(id: page_ids).includes(:section).to_a
      candidates = candidates.select { it.visible_to?(@roles) } unless @editor
      candidates.sort_by { [it.section.position, it.section.id, it.position, it.id] }
    end

    private

    # Only contexts stored without a route: one with a route matches by it alone, or the pattern
    # /books/:id would also claim /books/new, which the routes send elsewhere
    def best_pattern_matches(path)
      matching = Context.where(controller_path: nil).select(:id, :page_id, :pattern).to_a.select { it.matches?(path) }
      best = matching.map(&:specificity).max
      matching.select { it.specificity == best }
    end
  end
end

module Handbook
  # Help for the page being viewed, for the host's layout: add it to the host's controllers with
  # helper Handbook::ContextHelper (the engine's own controllers have it already).
  module ContextHelper
    def help_pages_for_current_page
      return @help_pages_for_current_page if defined?(@help_pages_for_current_page)

      user = Handbook.config.user_for(controller)
      resolver = ContextResolver.new(roles: Handbook.config.roles_for(user), editor: Handbook.config.editor?(user))
      @help_pages_for_current_page = resolver.pages(
        path: request.path, controller_path: controller.controller_path, action_name: controller.action_name
      ).to_a
    end

    # A navbar item: a menu of this page's help when there is some, else a link to all help
    def help_link_for_current_page
      render "handbook/shared/help_link", pages: help_pages_for_current_page
    end
  end
end

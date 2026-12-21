require "uri"

module Handbook
  # Turns a pasted URL, path or pattern into the host app's route: its pattern (/books/:id), and
  # the controller and action a request there runs. nil when no app page matches.
  module RouteRecognizer
    Route = Data.define(:pattern, :controller_path, :action_name)

    # Framework endpoints (blobs, health checks) aren't pages anyone reads help for
    SKIPPED_CONTROLLERS = %r{\A(rails|active_storage|action_mailbox|action_text)/}
    # Longer than any real app URL, and the lookup that calls this is public
    MAX_LENGTH = 2048

    module_function

    def call(input)
      path = normalize(input)
      return unless path

      Rails.application.reload_routes_unless_loaded
      routes = Rails.application.routes
      # A pattern recognizes like any path once each :param holds a value
      request = routes.request_class.new(Rack::MockRequest.env_for(path.gsub(/[:*]\w+/, "1"), method: "GET"))
      match = nil
      routes.router.recognize(request) do |route, params|
        next if match || !route.dispatcher?

        match = [route, params]
      end
      route, params = match
      return if route.nil? || params[:controller].to_s.match?(SKIPPED_CONTROLLERS)

      Route.new(pattern: clean_spec(route.path.spec.to_s), controller_path: params[:controller], action_name: params[:action])
    end

    # The path alone: no host, query or fragment, and no trailing slash
    def normalize(input)
      text = input.to_s.strip
      return if text.empty? || text.length > MAX_LENGTH

      text = encode(text)
      path = text.start_with?("/") ? text.sub(/[?#].*\z/m, "") : URI.parse(text).path
      return unless path&.start_with?("/")

      path = path.squeeze("/")
      path = (path.length > 1) ? path.delete_suffix("/") : path
      URI::RFC2396_PARSER.parse(path) && path # routing parses it the same way, so a stray % fails here
    rescue URI::InvalidURIError
      nil
    end

    # A path typed or pasted as text (/books/é, a space) percent-encoded, as a browser sends it
    def encode(text)
      text.b.gsub(/[^\x21-\x7e]/n) { format("%%%02X", it.ord) }.force_encoding(Encoding::UTF_8)
    end

    # Optional groups such as (.:format) never appear in a URL someone pastes
    def clean_spec(spec)
      spec = spec.gsub(/\([^()]*\)/, "") while spec.match?(/\([^()]*\)/)
      spec.empty? ? "/" : spec
    end
  end
end

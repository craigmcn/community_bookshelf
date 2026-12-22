require "json_schemer"

# Checks every /api/v1 response an integration test receives against doc/openapi.yaml, so
# bookshelf-api, bookshelf-spa's generated types and any other backend can trust the file (#271).
# The help engine's JSON at /help is checked too (#311).
module OpenapiContract
  SPEC_PATH = Rails.root.join("doc/openapi.yaml")
  PREFIX = "/api/v1"
  HELP_PREFIX = "/help"

  class << self
    # Help URLs answer HTML too, so only JSON requests there are held to the spec
    def covers?(request)
      request.path.start_with?("#{PREFIX}/") ||
        ((request.path == HELP_PREFIX || request.path.start_with?("#{HELP_PREFIX}/")) && request.format.json?)
    end

    def check!(request, response)
      return if request.request_method == "OPTIONS" # CORS preflight, answered by Rack::Cors

      # On help, a .json suffix picks the format as Accept does, and the home's own path is /help/
      path = request.path
      path = path.delete_suffix(".json").delete_suffix("/") unless path.start_with?("#{PREFIX}/")
      operation, template = find_operation(request.request_method.downcase, path)
      status = response.status.to_s
      unless operation
        return if status == "404" && !routed?(request) # tests that check a route doesn't exist
        return fail!("#{request.request_method} #{request.path} isn't in doc/openapi.yaml")
      end

      called << "#{request.request_method} #{template}" if status.start_with?("2") || status == "304"
      documented = operation.fetch("responses", {})
      key = [status, "default"].find { documented.key?(it) }
      pointer = if key
        response_schema_pointer("#/paths/#{escape(template)}/#{request.request_method.downcase}/responses/#{key}")
      elsif strict_document.fetch("x-common-responses", {}).key?(status)
        response_schema_pointer("#/x-common-responses/#{status}")
      else
        return fail!("#{request.request_method} #{template} returned #{status}, which doc/openapi.yaml doesn't list")
      end
      label = "#{request.request_method} #{template} #{status}"
      if pointer.nil?
        return if response.body.blank?
        return fail!("#{label} has a body, but doc/openapi.yaml documents none")
      end
      return if status == "304" && response.body.blank?
      return fail!("#{label} has no body, but doc/openapi.yaml documents one") if response.body.blank?
      unless response.media_type == "application/json"
        return fail!("#{label} is #{response.media_type.inspect}, but doc/openapi.yaml documents application/json")
      end

      errors = schemer.ref(pointer).validate(JSON.parse(response.body)).first(5)
      return if errors.empty?

      fail!("#{label} doesn't match doc/openapi.yaml:\n" +
        errors.map { "  #{it["data_pointer"].presence || "(root)"}: #{it["error"]}" }.join("\n"))
    end

    # The spec with additionalProperties: false on every object that lists its properties, so an
    # undocumented response field fails. OpenAPI 3.0 has no unevaluatedProperties, so an object
    # allOf is merged into one schema first; otherwise each part would reject the others' fields.
    def strict_document
      @strict_document ||= begin
        doc = YAML.safe_load_file(SPEC_PATH)
        strictify(doc, doc)
      end
    end

    def called = @called ||= Set.new

    # OPENAPI_COVERAGE=1 PARALLEL_WORKERS=1 bin/rails test test/controllers/api lists the documented
    # operations no test saw succeed, so their success bodies are never checked (one process,
    # since workers don't share state)
    def uncalled_operations
      strict_document.fetch("paths").flat_map do |path, operations|
        operations.keys.grep(/\A(get|post|put|patch|delete)\z/).map { "#{it.upcase} #{path}" }
      end - called.to_a
    end

    private

    def fail!(message)
      raise Minitest::Assertion, message
    end

    def schemer
      @schemer ||= JSONSchemer.openapi(strict_document)
    end

    # Rails routes some paths the spec leaves out (e.g. resources' PUT aliases), and a 404 there
    # would come from the controller, which should then be documented.
    def routed?(request)
      Rails.application.routes.recognize_path(request.path, method: request.request_method)
      true
    rescue ActionController::RoutingError
      false
    end

    def find_operation(method, path)
      templates.each do |template, regexp|
        next unless regexp.match?(path)

        operation = strict_document.dig("paths", template, method)
        return [operation, template] if operation
      end
      nil
    end

    # Literal segments before placeholders, so /readings/bulk wins over /readings/{id}. Matched
    # against the whole request path, under the path's own server if it has one (help's is /).
    def templates
      @templates ||= strict_document.fetch("paths")
        .map { |template, item| [template, (item.dig("servers", 0, "url") || PREFIX).chomp("/") + template] }
        .sort_by { |template, _| [template.count("{"), -template.length] }
        .map { |template, full| [template, Regexp.new("\\A" + Regexp.escape(full).gsub(/\\\{[^}]+\\\}/, "[^/]+") + "\\z")] }
    end

    # Nil when the response is documented without a JSON body (e.g. 415)
    def response_schema_pointer(pointer)
      response = resolve(strict_document, pointer)
      if response.key?("$ref")
        pointer = response["$ref"]
        response = resolve(strict_document, pointer)
      end
      "#{pointer}/content/application~1json/schema" if response.dig("content", "application/json", "schema")
    end

    # A JSON pointer inside a URI fragment, so a path template's braces are percent-encoded too
    def escape(segment) = URI.encode_uri_component(segment.gsub("~", "~0").gsub("/", "~1"))

    def resolve(doc, ref)
      ref.delete_prefix("#/").split("/").map { URI.decode_uri_component(it).gsub("~1", "/").gsub("~0", "~") }
        .reduce(doc) { |node, key| node.fetch(key) }
    end

    def strictify(node, doc)
      case node
      when Array then node.map { strictify(it, doc) }
      when Hash
        node = merge_all_of(node, doc) if node["allOf"]
        node = node.transform_values { strictify(it, doc) }
        node["additionalProperties"] = false if node["properties"] && !node.key?("additionalProperties")
        node
      else node
      end
    end

    def merge_all_of(node, doc)
      parts = node["allOf"].map { it.key?("$ref") ? resolve(doc, it["$ref"]) : it }
      parts = parts.map { it["allOf"] ? merge_all_of(it, doc) : it }
      return node unless parts.all? { it["properties"] }

      parts << node.except("allOf") if node["properties"]
      properties = parts.pluck("properties").reduce do |all, more|
        # allOf would demand both definitions; a plain merge would silently keep only the last
        clash = all.keys & more.keys
        raise ArgumentError, "allOf parts both define #{clash.join(", ")}; merge them by hand" if clash.any?

        all.merge(more)
      end
      merged = node.except("allOf").merge("type" => "object", "properties" => properties)
      required = parts.flat_map { it["required"] || [] }.uniq
      required.any? ? merged.merge("required" => required) : merged
    end
  end

  # Prepended to every integration session; the API tests then double as contract tests.
  module SessionHook
    def process(...)
      super.tap { OpenapiContract.check!(request, response) if OpenapiContract.covers?(request) }
    end
  end
end

ActionDispatch::Integration::Session.prepend(OpenapiContract::SessionHook)

if ENV["OPENAPI_COVERAGE"]
  Minitest.after_run do
    # Parallel workers check responses in their own processes, so this one saw none
    next puts("\nOPENAPI_COVERAGE needs PARALLEL_WORKERS=1: no API responses were checked in this process") if OpenapiContract.called.empty?

    missing = OpenapiContract.uncalled_operations
    puts "\ndoc/openapi.yaml operations no test saw succeed (#{missing.size}):", missing.sort.map { "  #{it}" }
  end
end

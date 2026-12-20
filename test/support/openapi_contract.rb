require "json_schemer"

# Checks every /api/v1 response an integration test receives against doc/openapi.yaml, so
# bookshelf-api, bookshelf-spa's generated types and any other backend can trust the file (#271).
module OpenapiContract
  SPEC_PATH = Rails.root.join("doc/openapi.yaml")
  PREFIX = "/api/v1"

  class << self
    def check!(request, response)
      return if request.request_method == "OPTIONS" # CORS preflight, answered by Rack::Cors

      operation, template = find_operation(request.request_method.downcase, request.path.delete_prefix(PREFIX))
      status = response.status.to_s
      unless operation
        return if status == "404" # tests that check a route doesn't exist
        return fail!("#{request.request_method} #{request.path} isn't in doc/openapi.yaml")
      end

      called << "#{request.request_method} #{template}"
      documented = operation.fetch("responses", {})
      key = [status, "default"].find { documented.key?(it) }
      pointer = if key
        response_schema_pointer("#/paths/#{escape(template)}/#{request.request_method.downcase}/responses/#{key}")
      elsif strict_document.fetch("x-common-responses", {}).key?(status)
        response_schema_pointer("#/x-common-responses/#{status}")
      else
        return fail!("#{request.request_method} #{template} returned #{status}, which doc/openapi.yaml doesn't list")
      end
      return if response.body.blank? # 204, 304
      return unless pointer # documented without a JSON body (e.g. 415)

      errors = schemer.ref(pointer).validate(JSON.parse(response.body)).first(5)
      return if errors.empty?

      fail!("#{request.request_method} #{template} #{status} doesn't match doc/openapi.yaml:\n" +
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

    # OPENAPI_COVERAGE=1 PARALLEL_WORKERS=1 bin/rails test test/controllers/api lists the
    # documented operations no test called (one process, since workers don't share state)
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

    def find_operation(method, path)
      templates.each do |template, regexp|
        next unless regexp.match?(path)

        operation = strict_document.dig("paths", template, method)
        return [operation, template] if operation
      end
      nil
    end

    # Literal segments before placeholders, so /readings/bulk wins over /readings/{id}
    def templates
      @templates ||= strict_document.fetch("paths").keys
        .sort_by { [it.count("{"), -it.length] }
        .map { [it, Regexp.new("\\A" + Regexp.escape(it).gsub(/\\\{[^}]+\\\}/, "[^/]+") + "\\z")] }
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

      merged = node.except("allOf").merge("type" => "object", "properties" => parts.pluck("properties").reduce(:merge))
      required = parts.flat_map { it["required"] || [] }.uniq
      required.any? ? merged.merge("required" => required) : merged
    end
  end

  # Prepended to every integration session; the API tests then double as contract tests.
  module SessionHook
    def process(...)
      super.tap { OpenapiContract.check!(request, response) if request.path.start_with?("#{PREFIX}/") }
    end
  end
end

ActionDispatch::Integration::Session.prepend(OpenapiContract::SessionHook)

if ENV["OPENAPI_COVERAGE"]
  Minitest.after_run do
    missing = OpenapiContract.uncalled_operations
    puts "\ndoc/openapi.yaml operations no test called (#{missing.size}):", missing.sort.map { "  #{it}" }
  end
end

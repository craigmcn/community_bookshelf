require "test_helper"

# The checker itself: if it quietly accepted everything, every API test would still pass.
class OpenapiContractTest < ActiveSupport::TestCase
  FakeRequest = Struct.new(:request_method, :path)
  FakeResponse = Struct.new(:status, :body, :media_type)

  def check(method, path, status, body, media_type: "application/json")
    OpenapiContract.check!(FakeRequest.new(method, path), FakeResponse.new(status, body.nil? ? "" : body.to_json, media_type))
  end

  test "doc/openapi.yaml is a valid OpenAPI 3.0 document" do
    errors = JSONSchemer.openapi(YAML.safe_load_file(OpenapiContract::SPEC_PATH)).validate.first(5)
    assert_empty errors.map { "#{it["data_pointer"]}: #{it["error"]}" }
  end

  test "accepts a documented response" do
    assert_nothing_raised do
      check("GET", "/api/v1/readings", 401, {error: "Not signed in"})
    end
  end

  test "rejects a field the schema doesn't list" do
    error = assert_raises(Minitest::Assertion) { check("GET", "/api/v1/readings", 401, {error: "x", hint: "y"}) }
    assert_match "GET /readings 401 doesn't match", error.message
  end

  test "rejects a wrong type" do
    assert_raises(Minitest::Assertion) { check("GET", "/api/v1/readings", 401, {error: 1}) }
  end

  test "rejects a status the operation doesn't list" do
    error = assert_raises(Minitest::Assertion) { check("GET", "/api/v1/readings", 418, {error: "x"}) }
    assert_match "returned 418, which doc/openapi.yaml doesn't list", error.message
  end

  test "accepts a status from x-common-responses on any operation" do
    assert_nothing_raised do
      check("GET", "/api/v1/tags", 429, {error: "Rate limit exceeded"})
    end
  end

  test "rejects an undocumented path unless it 404s because nothing routes it" do
    assert_raises(Minitest::Assertion) { check("GET", "/api/v1/nowhere", 200, {}) }
    check("GET", "/api/v1/readings/1/edit", 404, {error: "Not found"})
  end

  test "rejects a 404 from a routed path the spec leaves out" do
    error = assert_raises(Minitest::Assertion) { check("PUT", "/api/v1/readings/1", 404, {error: "Not found"}) }
    assert_match "PUT /api/v1/readings/1 isn't in doc/openapi.yaml", error.message
  end

  test "prefers a literal path segment over a placeholder" do
    error = assert_raises(Minitest::Assertion) { check("POST", "/api/v1/readings/bulk", 418, {}) }
    assert_match "POST /readings/bulk", error.message
  end

  test "skips the body of a response without one" do
    assert_nothing_raised do
      check("DELETE", "/api/v1/readings/1", 204, nil)
      check("GET", "/api/v1/readings", 304, nil)
    end
  end

  test "rejects a body where the spec documents none" do
    error = assert_raises(Minitest::Assertion) { check("DELETE", "/api/v1/readings/1", 204, {deleted: true}) }
    assert_match "has a body, but doc/openapi.yaml documents none", error.message
  end

  test "rejects an empty body where the spec documents one" do
    error = assert_raises(Minitest::Assertion) { check("GET", "/api/v1/readings", 200, nil) }
    assert_match "has no body, but doc/openapi.yaml documents one", error.message
  end

  test "rejects a documented JSON body sent as another media type" do
    error = assert_raises(Minitest::Assertion) { check("GET", "/api/v1/readings", 401, {error: "x"}, media_type: "text/html") }
    assert_match "is \"text/html\"", error.message
  end

  test "merges an object allOf so neither part rejects the other's fields" do
    schema = OpenapiContract.strict_document.dig("components", "schemas", "ReadingWithBookSummary")

    assert_nil schema["allOf"]
    assert_equal false, schema["additionalProperties"]
    assert_includes schema["properties"].keys, "status"
    assert_includes schema["properties"].keys, "book"
    assert_includes schema["required"], "book"
  end

  test "merges a node's own properties with its allOf parts" do
    doc = {"components" => {"schemas" => {
      "Base" => {"type" => "object", "required" => ["id"], "properties" => {"id" => {"type" => "integer"}}},
      "Child" => {"allOf" => [{"$ref" => "#/components/schemas/Base"}], "required" => ["name"], "properties" => {"name" => {"type" => "string"}}}
    }}}
    child = OpenapiContract.send(:strictify, doc, doc).dig("components", "schemas", "Child")

    assert_equal %w[id name], child["properties"].keys
    assert_equal %w[id name], child["required"]
    assert_equal false, child["additionalProperties"]
  end

  test "refuses to merge allOf parts that define the same property" do
    doc = {"components" => {"schemas" => {
      "A" => {"type" => "object", "properties" => {"id" => {"type" => "integer"}}},
      "B" => {"allOf" => [{"$ref" => "#/components/schemas/A"}, {"type" => "object", "properties" => {"id" => {"type" => "string"}}}]}
    }}}

    error = assert_raises(ArgumentError) { OpenapiContract.send(:strictify, doc, doc) }
    assert_match "both define id", error.message
  end
end

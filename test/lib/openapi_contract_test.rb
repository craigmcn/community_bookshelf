require "test_helper"

# The checker itself: if it quietly accepted everything, every API test would still pass.
class OpenapiContractTest < ActiveSupport::TestCase
  FakeRequest = Struct.new(:request_method, :path)
  FakeResponse = Struct.new(:status, :body)

  def check(method, path, status, body)
    OpenapiContract.check!(FakeRequest.new(method, path), FakeResponse.new(status, body.nil? ? "" : body.to_json))
  end

  test "doc/openapi.yaml is a valid OpenAPI 3.0 document" do
    errors = JSONSchemer.openapi(YAML.safe_load_file(OpenapiContract::SPEC_PATH)).validate.first(5)
    assert_empty errors.map { "#{it["data_pointer"]}: #{it["error"]}" }
  end

  test "accepts a documented response" do
    check("GET", "/api/v1/readings", 401, {error: "Not signed in"})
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
    check("GET", "/api/v1/tags", 429, {error: "Rate limit exceeded"})
  end

  test "rejects an undocumented path unless it 404s" do
    assert_raises(Minitest::Assertion) { check("GET", "/api/v1/nowhere", 200, {}) }
    check("GET", "/api/v1/readings/1/edit", 404, {error: "Not found"})
  end

  test "prefers a literal path segment over a placeholder" do
    error = assert_raises(Minitest::Assertion) { check("POST", "/api/v1/readings/bulk", 418, {}) }
    assert_match "POST /readings/bulk", error.message
  end

  test "skips the body of a response without one" do
    check("DELETE", "/api/v1/readings/1", 204, nil)
  end

  test "merges an object allOf so neither part rejects the other's fields" do
    schema = OpenapiContract.strict_document.dig("components", "schemas", "ReadingWithBookSummary")

    assert_nil schema["allOf"]
    assert_equal false, schema["additionalProperties"]
    assert_includes schema["properties"].keys, "status"
    assert_includes schema["properties"].keys, "book"
    assert_includes schema["required"], "book"
  end
end

require "test_helper"

# The CSP allows no inline scripts, so a chart must be a plain container the chart controller draws (#306)
class ChartsHelperTest < ActionView::TestCase
  test "each chart type renders a container with its data, and no script" do
    {pie_chart: "PieChart", column_chart: "ColumnChart", line_chart: "LineChart"}.each do |helper, type|
      html = send(helper, {Date.new(2026, 1, 1) => 3, Date.new(2026, 2, 1) => 0})

      assert_dom_equal %(<div class="text-center text-muted" style="height: 300px; line-height: 300px" data-controller="chart" data-chart-type-value="#{type}" data-chart-data-value='[["2026-01-01",3],["2026-02-01",0]]' data-chart-options-value="{}">Loading...</div>), html
    end
  end

  test "data is escaped into the attribute, not the page" do
    html = pie_chart({"</div><script>alert(1)</script>" => 1})

    assert_no_match "<script>", html
    assert_equal [["</div><script>alert(1)</script>", 1]], chart_attribute(html, "data")
  end

  test "data keeps its order, as the gem's chart_json did" do
    html = column_chart({"b" => 1, "a" => 2})

    assert_equal [["b", 1], ["a", 2]], chart_attribute(html, "data")
  end

  test "[series, x] keys and series hashes become Chartkick's series list" do
    expected = [{"name" => "Books", "data" => [["Jan", 1], ["Feb", 2]]}, {"name" => "Pages", "data" => [["Jan", 300]]}]

    assert_equal expected, chart_attribute(line_chart({["Books", "Jan"] => 1, ["Books", "Feb"] => 2, ["Pages", "Jan"] => 300}), "data")
    assert_equal expected, chart_attribute(line_chart([{name: "Books", data: {"Jan" => 1, "Feb" => 2}}, {name: "Pages", data: {"Jan" => 300}}]), "data")
  end

  test "other keywords are Chartkick options, and height is checked" do
    html = pie_chart({"a" => 1}, height: "200px", donut: true, colors: ["#000"])

    assert_includes html, "height: 200px; line-height: 200px"
    assert_equal({"donut" => true, "colors" => ["#000"]}, chart_attribute(html, "options"))
    assert_raises(ArgumentError) { pie_chart({}, height: "1px; background: red") }
  end

  private

  def chart_attribute(html, name)
    JSON.parse(Nokogiri::HTML.fragment(html).at("div")["data-chart-#{name}-value"])
  end
end

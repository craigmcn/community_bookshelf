require "test_helper"

# The CSP allows no inline scripts, so a chart must be a plain container the chart controller draws (#306)
class ChartsHelperTest < ActionView::TestCase
  test "each chart type renders a container with its data, and no script" do
    {pie_chart: "PieChart", column_chart: "ColumnChart", line_chart: "LineChart"}.each do |helper, type|
      html = send(helper, {Date.new(2026, 1, 1) => 3, Date.new(2026, 2, 1) => 0})

      assert_dom_equal %(<div class="text-center text-muted" style="height: 300px; line-height: 300px" data-controller="chart" data-chart-type-value="#{type}" data-chart-data-value='{"2026-01-01":3,"2026-02-01":0}' data-chart-options-value="{}">Loading...</div>), html
    end
  end

  test "data is escaped into the attribute, not the page" do
    html = pie_chart({"</div><script>alert(1)</script>" => 1})

    assert_no_match "<script>", html
    assert_equal({"</div><script>alert(1)</script>" => 1}, JSON.parse(Nokogiri::HTML.fragment(html).at("div")["data-chart-data-value"]))
  end
end

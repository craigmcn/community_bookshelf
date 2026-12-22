# Chartkick's view helpers draw each chart with an inline <script>, which the CSP blocks (#306).
# These render the same container with the data in attributes, for the chart controller to draw.
module ChartsHelper
  CHART_TYPES = {pie: "PieChart", column: "ColumnChart", line: "LineChart"}.freeze
  # The gem's own check: height lands in a style attribute
  HEIGHT_FORMAT = /\A[a-zA-Z0-9%.]*\z/

  def pie_chart(data, **) = chart_tag(:pie, data, **)

  def column_chart(data, **) = chart_tag(:column, data, **)

  def line_chart(data, **) = chart_tag(:line, data, **)

  # Like the gem, any keyword other than height is passed to Chartkick as an option
  def chart_tag(type, data, height: "300px", **options)
    height = height.to_s
    raise ArgumentError, "Invalid height" unless HEIGHT_FORMAT.match?(height)

    tag.div "Loading...", class: "text-center text-muted", style: "height: #{height}; line-height: #{height}",
      data: {controller: "chart", chart_type_value: CHART_TYPES.fetch(type),
             chart_data_value: chart_data(data).to_json, chart_options_value: options.to_json}
  end

  private

  # The gem's chart_json: pairs keep a Hash's order in JavaScript, and [series, x] keys become series
  def chart_data(data)
    case data
    when Hash
      key = data.keys.first
      if key.is_a?(Array) && key.size == 2
        data.group_by { |k, _| k[0] }.map { |name, rows| {name: name, data: rows.map { |k, v| [k[1], v] }} }
      else
        data.to_a
      end
    when Array
      data.map { |series| (series.is_a?(Hash) && series[:data].is_a?(Hash)) ? series.merge(data: series[:data].to_a) : series }
    else
      data
    end
  end
end

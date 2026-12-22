# Chartkick's view helpers draw each chart with an inline <script>, which the CSP blocks (#306).
# These render the same container with the data in attributes, for the chart controller to draw.
module ChartsHelper
  CHART_TYPES = {pie: "PieChart", column: "ColumnChart", line: "LineChart"}.freeze

  def pie_chart(data, **) = chart_tag(:pie, data, **)

  def column_chart(data, **) = chart_tag(:column, data, **)

  def line_chart(data, **) = chart_tag(:line, data, **)

  def chart_tag(type, data, height: "300px", options: {})
    tag.div "Loading...", class: "text-center text-muted", style: "height: #{height}; line-height: #{height}",
      data: {controller: "chart", chart_type_value: CHART_TYPES.fetch(type), chart_data_value: data.to_json, chart_options_value: options.to_json}
  end
end

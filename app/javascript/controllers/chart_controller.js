import { Controller } from "@hotwired/stimulus"
import Chartkick from "chartkick"
import "chartkick/chart.js"

// Draws a Chartkick chart from data attributes (ChartsHelper), since the CSP blocks the inline
// script Chartkick's own helpers write (#306). Destroyed on disconnect, so Turbo's cache and
// navigation don't leave Chart.js instances behind.
const TYPES = ["PieChart", "ColumnChart", "LineChart"]

export default class extends Controller {
  static values = { type: String, data: Object, options: Object }

  connect() {
    if (!TYPES.includes(this.typeValue)) return
    this.element.style.lineHeight = ""
    this.chart = new Chartkick[this.typeValue](this.element, this.dataValue, this.optionsValue)
  }

  disconnect() {
    this.chart?.destroy()
    this.chart = null
  }
}

import { Controller } from "@hotwired/stimulus"
import Chartkick from "chartkick"
import "chartkick/chart.js"

// Draws a Chartkick chart from data attributes (ChartsHelper), since the CSP blocks the inline
// script Chartkick's own helpers write (#306). Destroyed on disconnect, so Turbo's cache and
// navigation don't leave Chart.js instances behind.
const TYPES = ["PieChart", "ColumnChart", "LineChart"]

export default class extends Controller {
  static values = { type: String, data: Array, options: Object }

  connect() {
    // A preview is replaced by the fresh page a moment later, which draws it then
    if (document.documentElement.hasAttribute("data-turbo-preview")) return
    if (!TYPES.includes(this.typeValue)) return
    this.chart = new Chartkick[this.typeValue](this.element, this.dataValue, this.optionsValue)
  }

  disconnect() {
    this.chart?.destroy()
    this.chart = null
  }
}

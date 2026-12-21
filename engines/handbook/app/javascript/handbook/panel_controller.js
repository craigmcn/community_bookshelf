import { Controller } from "@hotwired/stimulus"

// The help panel: loads its first page when Bootstrap opens it, marks the page picked from
// its list (moving focus to it once loaded), and closes before Turbo caches the page, so Back
// doesn't restore it open.
export default class extends Controller {
  static targets = ["frame", "link"]
  static values = { src: String }

  connect() {
    // Bootstrap's dotted event names don't parse as Stimulus actions
    this.load = this.load.bind(this)
    this.close = this.close.bind(this)
    this.element.addEventListener("show.bs.offcanvas", this.load)
    document.addEventListener("turbo:before-cache", this.close)
  }

  disconnect() {
    this.element.removeEventListener("show.bs.offcanvas", this.load)
    document.removeEventListener("turbo:before-cache", this.close)
  }

  load() {
    if (!this.frameTarget.getAttribute("src")) this.frameTarget.src = this.srcValue
  }

  select(event) {
    this.focusOnLoad = true
    this.linkTargets.forEach((link) => {
      const picked = link === event.currentTarget
      link.classList.toggle("active", picked)
      picked ? link.setAttribute("aria-current", "true") : link.removeAttribute("aria-current")
    })
  }

  // A page picked from the list is announced by moving focus to its title
  loaded() {
    if (!this.focusOnLoad) return

    this.focusOnLoad = false
    this.frameTarget.querySelector("h3")?.focus()
  }

  // Bootstrap's hide is animated and the snapshot is taken at once, so after hiding it (which
  // also releases its focus trap), undo what show set. "showing" covers a panel still opening.
  close() {
    if (!["show", "showing", "hiding"].some((name) => this.element.classList.contains(name))) return

    this.element.querySelector("[data-bs-dismiss='offcanvas']")?.click()
    this.element.classList.remove("show", "showing", "hiding")
    ;["aria-modal", "role"].forEach((name) => this.element.removeAttribute(name))
    document.querySelectorAll(".offcanvas-backdrop").forEach((backdrop) => backdrop.remove())
    ;["overflow", "padding-right"].forEach((name) => document.body.style.removeProperty(name))
    ;["data-bs-overflow", "data-bs-padding-right"].forEach((name) => document.body.removeAttribute(name))
  }
}

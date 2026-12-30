import { Controller } from "@hotwired/stimulus"

// Moves the navbar links that don't fit on one row into a "More" dropdown,
// from the end. Only toggles server-rendered elements, so without JS (or in
// the collapsed mobile menu, which stacks vertically) every link shows as usual.
export default class extends Controller {
  static targets = ["item", "more", "menuItem"]

  connect() {
    // The row and its menus change the free space; the list's own items change what must fit
    // (e.g. a late-loading icon). Rendering a frame later keeps our own hiding out of the observer's loop
    this.resizeObserver = new ResizeObserver(() => this.scheduleRender())
    const row = this.element.parentElement
    const watched = [row, ...row.children, ...this.element.children].filter((el) => el !== this.element)
    watched.forEach((el) => this.resizeObserver.observe(el))
    this.render()
  }

  disconnect() {
    this.resizeObserver?.disconnect()
    cancelAnimationFrame(this.frame)
  }

  scheduleRender() {
    cancelAnimationFrame(this.frame)
    this.frame = requestAnimationFrame(() => this.render())
  }

  render() {
    this.reset()
    if (getComputedStyle(this.element).flexDirection !== "row" || this.fits()) return

    this.moreTarget.hidden = false
    this.element.classList.add("navbar-nav-overflowing")
    for (let index = this.itemTargets.length - 1; index >= 0 && !this.fits(); index--) {
      this.itemTargets[index].hidden = true
      this.menuItemTargets[index].hidden = false
    }
  }

  reset() {
    this.itemTargets.forEach((item) => (item.hidden = false))
    this.menuItemTargets.forEach((item) => (item.hidden = true))
    this.moreTarget.hidden = true
    this.element.classList.remove("navbar-nav-overflowing")
  }

  // The list shrinks to the row's free space (min-width: 0) while its nowrap links overflow it
  fits() {
    return this.element.scrollWidth <= this.element.clientWidth
  }
}

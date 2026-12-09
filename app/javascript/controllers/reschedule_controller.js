import { Controller } from "@hotwired/stimulus"

// Swiping a reminder left reveals a clock, and swiping far enough opens its When field to give it a new time. The
// swipe is the row scrolling sideways onto a second, violet column, snapping back once the field opens.
export default class extends Controller {
  static targets = ["track", "content", "form", "input", "errors"]

  connect() {
    this.observer = new IntersectionObserver(([entry]) => this.#swiped(entry.intersectionRatio), {
      root: this.trackTarget,
      threshold: [0.6, 0.9]
    })
    this.observer.observe(this.contentTarget)
  }

  disconnect() {
    this.observer.disconnect()
  }

  // iOS only raises the keyboard for focus given while handling a touch, which the swipe's scrolling isn't.
  focus() {
    if (!this.formTarget.hidden) this.inputTarget.focus()
  }

  close() {
    this.formTarget.hidden = true
    this.formTarget.reset()
    this.errorsTarget.replaceChildren()
  }

  submitted({ detail: { success } }) {
    if (success) this.close()
  }

  #swiped(ratio) {
    this.element.toggleAttribute("data-armed", ratio < 0.9)
    if (ratio >= 0.6) return

    this.element.removeAttribute("data-armed")
    this.trackTarget.scrollTo({ left: 0, behavior: "smooth" })
    this.formTarget.hidden = false
    this.inputTarget.focus()
    this.inputTarget.select()
  }
}

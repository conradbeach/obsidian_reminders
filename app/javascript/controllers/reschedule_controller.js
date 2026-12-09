import { Controller } from "@hotwired/stimulus"

// Swiping a reminder left reveals a clock, and swiping far enough opens its When field to give it a new time. The
// swipe is the row scrolling sideways onto a second, violet column. Opening needs a swipe past halfway, so the row
// always comes to rest on the clock, and then fades back into place rather than scrolling back.
export default class extends Controller {
  static targets = ["track", "content", "form", "input", "errors"]

  connect() {
    this.observer = new IntersectionObserver(([entry]) => this.#swiped(entry.intersectionRatio), {
      root: this.trackTarget,
      threshold: [0.5, 0.9]
    })
    this.observer.observe(this.contentTarget)
  }

  disconnect() {
    this.observer.disconnect()
    clearTimeout(this.settleTimer)
  }

  // iOS only raises the keyboard for focus given while handling a touch, which the swipe's scrolling isn't.
  focus() {
    if (!this.formTarget.hidden) this.inputTarget.focus()
  }

  // Waits for scrolling to stop, since moving the row back while a finger is still down doesn't stick. Safari only
  // recently gained scrollend, so a pause in scroll events counts too.
  scrolled() {
    clearTimeout(this.settleTimer)
    this.settleTimer = setTimeout(() => this.settled(), 150)
  }

  async settled() {
    clearTimeout(this.settleTimer)
    if (this.formTarget.hidden || this.trackTarget.scrollLeft === 0 || this.returning) return

    this.returning = true
    const motion = !matchMedia("(prefers-reduced-motion: reduce)").matches
    if (motion) await this.trackTarget.animate([{ opacity: 1 }, { opacity: 0 }], { duration: 150, easing: "ease-in" }).finished
    this.trackTarget.scrollTo({ left: 0, behavior: "instant" })
    if (motion) this.trackTarget.animate([{ opacity: 0 }, { opacity: 1 }], { duration: 150, easing: "ease-out" })
    this.returning = false
  }

  close() {
    this.formTarget.hidden = true
    this.formTarget.reset()
    this.errorsTarget.replaceChildren()
  }

  submitted({ detail: { success } }) {
    if (success) this.close()
  }

  // A row that's hidden (marked done) also stops intersecting, so only a scrolled track counts as a swipe.
  #swiped(ratio) {
    const swiping = this.trackTarget.scrollLeft > 0
    this.element.toggleAttribute("data-armed", swiping && ratio < 0.9)
    if (!swiping || ratio >= 0.5 || !this.formTarget.hidden) return

    this.formTarget.hidden = false
    this.inputTarget.focus()
    this.inputTarget.select()
  }
}

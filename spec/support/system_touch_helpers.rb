# Touches sent through Chrome's input pipeline, as a phone's touchscreen sends them, so they scroll like a finger.
module SystemTouchHelpers
  # A finger dragging the element most of the way to the left and letting go.
  def swipe_left(element)
    box = element.native.bounding_box
    y = box["y"] + 20
    drag(0.step(0.7, 0.07).map { box["x"] + (box["width"] * (0.9 - it)) }, height: y)
  end

  # A finger touching at the first of the horizontal positions, moving through the rest at the height, and lifting.
  def drag(lefts, height:)
    with_touchscreen do |touch|
      touch.call("touchStart", x: lefts.first, y: height)
      lefts.drop(1).each do |left|
        touch.call("touchMove", x: left, y: height)
        sleep 0.016
      end
      touch.call("touchEnd")
    end
  end

  def with_touchscreen
    page.driver.with_playwright_page do |playwright_page|
      session = playwright_page.context.new_cdp_session(playwright_page)
      yield lambda { |type, **point|
        session.send_message("Input.dispatchTouchEvent", params: { type:, touchPoints: [point].compact_blank })
      }
    end
  end
end

RSpec.configure do |config|
  config.include SystemTouchHelpers, type: :system
end

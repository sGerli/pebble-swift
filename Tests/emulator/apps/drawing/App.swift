import Pebble

// A round screen has no pixels in its corner.
let shift = Platform.isRound ? 120 : 0

nonisolated(unsafe) var draws = 0
nonisolated(unsafe) var tokensFreed = 0

final class Token {
  deinit { tokensFreed += 1 }
}

func square(_ x: Int, _ y: Int) -> GRect { GRect(x: x + shift, y: y + shift, width: 20, height: 20) }

func isBlack(_ screen: OpaquePointer?, _ x: Int, _ y: Int) -> Bool {
  let x = x + shift
  let row = gbitmap_get_data_row_info(screen, UInt16(y + shift)).data!
  if Platform.isColor { return row[x] == GColor8.black.argb }
  return row[x / 8] >> UInt8(x % 8) & 1 == 0
}

func draw(_ g: Graphics, _ bounds: GRect, _ dot: Bitmap, _ box: VectorImage) {
  draws += 1
  g.setFill(.white)
  g.fill(bounds)
  g.setFill(.black)
  g.fill(square(0, 0))
  g.setStroke(.black, width: 3)
  g.line(from: GPoint(x: shift, y: shift + 40), to: GPoint(x: shift + 20, y: shift + 40))
  g.fillCircle(GPoint(x: shift + 10, y: shift + 60), radius: 8)
  g.setStroke(.black)
  g.strokeCircle(GPoint(x: shift + 40, y: shift + 60), radius: 8)
  g.stroke(square(30, 0))
  g.draw(dot, in: GRect(x: shift + 60, y: shift, width: 16, height: 16))
  g.text("MMM", in: GRect(x: shift, y: shift + 70, width: 60, height: 24), font: .gothic18Bold, color: .black)
  g.draw(box, at: GPoint(x: shift + 60, y: shift + 25))
  g.setStroke(.black, width: 3)
  g.strokeArc(in: square(60, 40), from: 0, to: 180)
  g.setFill(.black)
  g.fillArc(in: square(60, 65), thickness: 5, from: 180, to: 360)
  guard draws == 1 else { return }

  check("bounds", bounds == GRect(x: 0, y: 0, width: Int(bounds.size.w), height: Int(bounds.size.h)))
  let screen = graphics_capture_frame_buffer(g.raw)
  check("filled", isBlack(screen, 10, 10))
  check("not filled", !isBlack(screen, 30, 30))
  check("line", isBlack(screen, 10, 40) && isBlack(screen, 10, 41) && !isBlack(screen, 10, 45))
  check("filled circle", isBlack(screen, 10, 60))
  check("circle", isBlack(screen, 48, 60) && !isBlack(screen, 40, 60))
  check("rectangle", isBlack(screen, 40, 0) && !isBlack(screen, 40, 10))
  check("bitmap", isBlack(screen, 68, 8) && !isBlack(screen, 60, 0))
  check("vector image", isBlack(screen, 68, 30) && !isBlack(screen, 68, 39))
  check("arc", isBlack(screen, 79, 50) && !isBlack(screen, 61, 50) && !isBlack(screen, 70, 50))
  check("filled arc", isBlack(screen, 62, 75) && !isBlack(screen, 77, 75) && !isBlack(screen, 70, 75))
  var ink = 0
  for y in 70..<94 { for x in 0..<60 where isBlack(screen, x, y) { ink += 1 } }
  check("text", ink > 40)
  _ = graphics_release_frame_buffer(g.raw, screen)
}

@main struct Drawing: PebbleApp {
  func launch() {
    let dot = Bitmap(resource: RESOURCE_ID_DOT)
    check("bitmap bounds", dot?.bounds == GRect(x: 0, y: 0, width: 16, height: 16))
    let box = VectorImage(resource: RESOURCE_ID_BOX)
    check("vector image size", box?.size == GSize(width: 16, height: 12))
    check("no such vector image", VectorImage(resource: RESOURCE_ID_DOT) == nil)
    check("no such bitmap", Bitmap(resource: 9999) == nil)

    let below = Window()
    below.push(animated: false)
    let window = Window()
    let token = Token()
    let canvas = Canvas(frame: window.bounds) { g, bounds in
      if let dot, let box { draw(g, bounds, dot, box) }
      withExtendedLifetime(token) {}
    }
    window.add(canvas)
    let image = BitmapLayer(frame: GRect(x: shift + 40, y: shift + 20, width: 16, height: 16), bitmap: dot)
    window.add(image)
    image.bitmap = nil
    image.bitmap = dot
    window.push(animated: false)
    _ = app_timer_register(500, { _ in
      check("drawn", draws >= 1)
      window_stack_pop(false)
      _ = app_timer_register(500, { _ in
        check("freed", tokensFreed == 1)
        done()
      }, nil)
    }, nil)
  }
}

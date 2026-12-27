import Pebble

@main struct Values: PebbleApp {
  func launch() {
    window_stack_push(window_create(), false)

    let rect = GRect(x: 0, y: 0, width: 100, height: 50)
    check("rect fields", rect.origin.x == 0 && rect.size.w == 100 && rect.size.h == 50)
    check("center", rect.center == GPoint(x: 50, y: 25))
    check("center with origin", GRect(x: 10, y: -20, width: 100, height: 50).center == GPoint(x: 60, y: 5))
    check("inset", rect.inset(by: 10) == GRect(x: 10, y: 10, width: 80, height: 30))
    check("inset past nothing", rect.inset(by: 40) == GRect(x: 40, y: 25, width: 20, height: 0))
    check("clamped high", GPoint(x: 100_000, y: 0).x == Int16.max)
    check("clamped low", GPoint(x: -100_000, y: 0).x == Int16.min)
    check("size", GSize(width: 3, height: 4) != GSize(width: 4, height: 3))

    let middle = GPoint(x: 50, y: 50)
    check("up", middle.moved(by: 40, degrees: 0) == GPoint(x: 50, y: 10))
    check("right", middle.moved(by: 40, degrees: 90) == GPoint(x: 90, y: 50))
    check("down and left", middle.moved(by: 40, degrees: 225) == GPoint(x: 22, y: 78))
    check("more than a circle", middle.moved(by: 40, degrees: 540) == GPoint(x: 50, y: 90))
    check("backwards", middle.moved(by: 40, degrees: -90) == GPoint(x: 10, y: 50))

    check("red", GColor8.red.argb == 0b1111_0000)
    check("oxford blue", GColor8.oxfordBlue.argb == 0b1100_0001)
    check("clear", GColor8.clear.argb == 0)
    check("rgb", GColor8(red: 255, green: 0, blue: 0) == .red)
    check("rgb rounds down", GColor8(red: 254, green: 63, blue: 64).argb == 0b1111_0001)

    check("system font", Font.bitham42Bold.raw != nil)
    check("fonts differ", Font.gothic14.raw != Font.gothic28Bold.raw)

    let screen = Window().bounds.size
    check("screen size", screen == GSize(width: Platform.screenWidth, height: Platform.screenHeight))
    #if PBL_ROUND
    check("round", Platform.isRound)
    #else
    check("rectangular", !Platform.isRound)
    #endif
    #if PBL_COLOR
    check("colour", Platform.isColor)
    #else
    check("black and white", !Platform.isColor)
    #endif

    log("a message")
    log("a value:", 42)
    log("a negative value:", -42)
    done()
  }
}

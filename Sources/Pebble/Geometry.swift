// Coordinates are 16 bits wide on the watch. These take Int and clamp.

/// The SDK has 0x10000 to a full circle.
func trigAngle(_ degrees: Int) -> Int32 { Int32(degrees % 360 * 0x10000 / 360) }

/// `ratio` is from -0xFFFF to 0xFFFF. Rounded to the nearest.
private func scaled(_ distance: Int, _ ratio: Int32) -> Int {
  let product = distance * Int(ratio)
  return (product + (product < 0 ? -0x7FFF : 0x7FFF)) / 0xFFFF
}

extension GPoint: @retroactive Equatable {
  /// Values that do not fit 16 bits become the nearest that does.
  public init(x: Int, y: Int) {
    self.init(x: Int16(clamping: x), y: Int16(clamping: y))
  }

  /// The point `distance` away in a direction, for a clock's hands and marks:
  /// 0 degrees is up, 90 is to the right.
  public func moved(by distance: Int, degrees: Int) -> GPoint {
    let angle = trigAngle(degrees)
    return GPoint(
      x: Int(x) + scaled(distance, sin_lookup(angle)),
      y: Int(y) - scaled(distance, cos_lookup(angle)))
  }

  public static func == (a: GPoint, b: GPoint) -> Bool { a.x == b.x && a.y == b.y }
}

extension GSize: @retroactive Equatable {
  /// Values that do not fit 16 bits become the nearest that does.
  public init(width: Int, height: Int) {
    self.init(w: Int16(clamping: width), h: Int16(clamping: height))
  }

  public static func == (a: GSize, b: GSize) -> Bool { a.w == b.w && a.h == b.h }
}

extension GRect: @retroactive Equatable {
  /// Values that do not fit 16 bits become the nearest that does.
  public init(x: Int, y: Int, width: Int, height: Int) {
    self.init(origin: GPoint(x: x, y: y), size: GSize(width: width, height: height))
  }

  public static func == (a: GRect, b: GRect) -> Bool { a.origin == b.origin && a.size == b.size }

  /// The point in its middle.
  public var center: GPoint {
    GPoint(x: Int(origin.x) + Int(size.w) / 2, y: Int(origin.y) + Int(size.h) / 2)
  }

  /// The rectangle with `distance` taken off each side. A side too short for
  /// that becomes 0 long, at its middle.
  public func inset(by distance: Int) -> GRect {
    func inset(_ start: Int16, _ length: Int16) -> (Int, Int) {
      let left = Int(length) - 2 * distance
      return left >= 0
        ? (Int(start) + distance, left) : (Int(start) + Int(length) / 2, 0)
    }
    let (x, width) = inset(origin.x, size.w)
    let (y, height) = inset(origin.y, size.h)
    return GRect(x: x, y: y, width: width, height: height)
  }
}

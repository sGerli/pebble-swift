/// Draws in a `Canvas`. Use it only while the canvas's closure runs.
public struct Graphics {
  /// For the SDK's `graphics_*` functions, which do more than these.
  public let raw: OpaquePointer

  public func setFill(_ color: GColor8) { graphics_context_set_fill_color(raw, color) }

  public func setStroke(_ color: GColor8, width: Int = 1) {
    graphics_context_set_stroke_color(raw, color)
    graphics_context_set_stroke_width(raw, UInt8(clamping: width))
  }

  public func fill(_ rect: GRect, cornerRadius: Int = 0) {
    graphics_fill_rect(
      raw, rect, UInt16(clamping: cornerRadius), cornerRadius > 0 ? GCornersAll : GCornerNone)
  }

  public func stroke(_ rect: GRect) { graphics_draw_rect(raw, rect) }

  public func line(from start: GPoint, to end: GPoint) { graphics_draw_line(raw, start, end) }

  public func fillCircle(_ center: GPoint, radius: Int) {
    graphics_fill_circle(raw, center, UInt16(clamping: radius))
  }

  public func strokeCircle(_ center: GPoint, radius: Int) {
    graphics_draw_circle(raw, center, UInt16(clamping: radius))
  }

  public func text(
    _ text: StaticString, in rect: GRect, font: Font, color: GColor8,
    alignment: GTextAlignment = GTextAlignmentCenter
  ) {
    draw(text.cString, rect, font, color, alignment)
  }

  public func text<let n: Int>(
    _ text: FixedString<n>, in rect: GRect, font: Font, color: GColor8,
    alignment: GTextAlignment = GTextAlignmentCenter
  ) {
    text.withCString { draw($0, rect, font, color, alignment) }
  }

  /// For text written in place, `text("\(steps)", in: ...)`: up to 127 bytes.
  @_disfavoredOverload
  public func text(
    _ text: FixedString<128>, in rect: GRect, font: Font, color: GColor8,
    alignment: GTextAlignment = GTextAlignmentCenter
  ) {
    text.withCString { draw($0, rect, font, color, alignment) }
  }

  private func draw(
    _ text: UnsafePointer<CChar>, _ rect: GRect, _ font: Font, _ color: GColor8,
    _ alignment: GTextAlignment
  ) {
    graphics_context_set_text_color(raw, color)
    graphics_draw_text(raw, text, font.raw, rect, GTextOverflowModeWordWrap, alignment, nil)
  }

  public func draw(_ bitmap: Bitmap, in rect: GRect) {
    graphics_draw_bitmap_in_rect(raw, bitmap.raw, rect)
  }
}

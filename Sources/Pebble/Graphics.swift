/// Draws in a `Canvas`. Use it only while the canvas's closure runs.
public struct Graphics {
  /// For the SDK's `graphics_*` functions, which do more than these.
  public let raw: OpaquePointer

  /// The color of `fill` and its relatives, until the next `setFill`.
  public func setFill(_ color: GColor8) { graphics_context_set_fill_color(raw, color) }

  /// The color and width of lines and outlines, until the next `setStroke`.
  /// Rectangles always have an outline of 1 pixel.
  public func setStroke(_ color: GColor8, width: Int = 1) {
    graphics_context_set_stroke_color(raw, color)
    graphics_context_set_stroke_width(raw, UInt8(clamping: width))
  }

  /// `cornerRadius` rounds all four corners.
  public func fill(_ rect: GRect, cornerRadius: Int = 0) {
    graphics_fill_rect(
      raw, rect, UInt16(clamping: cornerRadius), cornerRadius > 0 ? GCornersAll : GCornerNone)
  }

  /// Draws the outline.
  public func stroke(_ rect: GRect) { graphics_draw_rect(raw, rect) }

  /// A width of 3 or more has round ends.
  public func line(from start: GPoint, to end: GPoint) { graphics_draw_line(raw, start, end) }

  /// Fills a circle around `center`.
  public func fillCircle(_ center: GPoint, radius: Int) {
    graphics_fill_circle(raw, center, UInt16(clamping: radius))
  }

  /// Draws the outline of a circle around `center`.
  public func strokeCircle(_ center: GPoint, radius: Int) {
    graphics_draw_circle(raw, center, UInt16(clamping: radius))
  }

  /// Draws a part of a circle's outline, clockwise, in the stroke color. 0
  /// degrees is up; `end` has to be more than `start`. The circle is the largest
  /// one in the middle of `rect`.
  public func strokeArc(in rect: GRect, from start: Int, to end: Int) {
    graphics_draw_arc(raw, rect, GOvalScaleModeFitCircle, arcAngle(start), arcAngle(end))
  }

  /// Fills a part of a ring, `thickness` wide from the outside in, such as for
  /// progress. The angles are those of `strokeArc`.
  public func fillArc(in rect: GRect, thickness: Int, from start: Int, to end: Int) {
    graphics_fill_radial(
      raw, rect, GOvalScaleModeFitCircle, UInt16(clamping: thickness), arcAngle(start),
      arcAngle(end))
  }

  /// Unlike `trigAngle`, 360 is not 0.
  private func arcAngle(_ degrees: Int) -> Int32 { Int32(degrees * 0x10000 / 360) }

  /// Draws text from the top of `rect`, in as many lines as fit.
  public func text(
    _ text: StaticString, in rect: GRect, font: Font, color: GColor8,
    alignment: GTextAlignment = GTextAlignmentCenter
  ) {
    draw(text.cString, rect, font, color, alignment)
  }

  /// Draws text from the top of `rect`, in as many lines as fit.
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

  /// Repeats a bitmap that is smaller than `rect`.
  public func draw(_ bitmap: Bitmap, in rect: GRect) {
    graphics_draw_bitmap_in_rect(raw, bitmap.raw, rect)
  }

  /// Draws `image` with its top left at `point`.
  public func draw(_ image: VectorImage, at point: GPoint) {
    gdraw_command_image_draw(raw, image.raw, point)
  }
}

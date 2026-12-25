/// Shows text. It keeps the text itself, in `capacity` bytes that include the
/// zero at the end.
public final class TextLayer: Layer {
  private let layer: OpaquePointer
  private let buffer: UnsafeMutablePointer<CChar>
  private let capacity: Int

  public var font: Font {
    didSet { text_layer_set_font(layer, font.raw) }
  }
  public var color: GColor8 = .black {
    didSet { text_layer_set_text_color(layer, color) }
  }
  public var backgroundColor: GColor8 = .white {
    didSet { text_layer_set_background_color(layer, backgroundColor) }
  }
  public var alignment: GTextAlignment = GTextAlignmentLeft {
    didSet { text_layer_set_text_alignment(layer, alignment) }
  }

  public init(frame: GRect, font: Font = .gothic24, capacity: Int = 64) {
    let layer = created(text_layer_create(frame))
    let bytes = max(capacity, 1)
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: bytes)
    buffer[0] = 0
    self.layer = layer
    self.buffer = buffer
    self.capacity = bytes - 1
    self.font = font
    super.init(raw: created(text_layer_get_layer(layer))) { _ in
      text_layer_destroy(layer)
      buffer.deallocate()
    }
    text_layer_set_font(layer, font.raw)
    text_layer_set_text(layer, buffer)
  }

  public var text: UnsafePointer<CChar> { UnsafePointer(buffer) }

  public func setText(_ text: StaticString) {
    setText { $0.append(text) }
  }

  public func setText<let n: Int>(_ text: FixedString<n>) {
    setText { $0.append(text) }
  }

  /// For text written in place, `setText("Steps: \(steps)")`: up to 127 bytes
  /// of it. Use the form with a closure for more.
  @_disfavoredOverload
  public func setText(_ text: FixedString<128>) {
    setText { $0.append(text) }
  }

  public func setText(_ build: (inout TextBuffer) -> Void) {
    var text = TextBuffer(buffer, capacity: capacity)
    build(&text)
    text.finish()
    setNeedsDisplay()
  }

  /// `format` is that of C's `strftime`: "%H:%M", "%a %d". The text is empty if
  /// it does not fit.
  public func setText(_ time: Time, format: StaticString) {
    var tm = time.raw
    if strftime(buffer, capacity + 1, format.cString, &tm) == 0 { buffer[0] = 0 }
    setNeedsDisplay()
  }

  /// For text that is a `String` already. Using `String` makes an app about 15 KB
  /// larger; the other forms do not.
  public func setText(string: String) {
    setText { $0.append(string: string) }
  }
}

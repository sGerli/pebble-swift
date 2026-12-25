/// Shows text. It keeps text with values in it itself, in `capacity` bytes that
/// include the zero at the end.
///
/// Setting the text it already shows does not draw it again, so it is fine to
/// set it every second or minute.
public final class TextLayer: Layer {
  private let layer: OpaquePointer
  /// nil until the first text that is not a literal, which many labels never
  /// have.
  private var buffer: UnsafeMutablePointer<CChar>?
  private let capacity: Int

  /// The layer keeps it.
  public var font: Font {
    didSet { text_layer_set_font(layer, font.raw) }
  }
  /// Of the text.
  public var color: GColor8 = .black {
    didSet { text_layer_set_text_color(layer, color) }
  }
  /// `.clear` shows what is under the layer.
  public var backgroundColor: GColor8 = .white {
    didSet { text_layer_set_background_color(layer, backgroundColor) }
  }
  /// `.left`, `.center` or `.right`.
  public var alignment: GTextAlignment = GTextAlignmentLeft {
    didSet { text_layer_set_text_alignment(layer, alignment) }
  }

  /// `capacity` is the most bytes of UTF-8 the text can have, with one for the
  /// end. Longer text is cut.
  public init(frame: GRect, font: Font = .gothic24, capacity: Int = 64) {
    let layer = created(text_layer_create(frame))
    self.layer = layer
    self.capacity = max(capacity, 1) - 1
    self.font = font
    super.init(
      raw: created(text_layer_get_layer(layer)), object: layer, destroy: text_layer_destroy)
    text_layer_set_font(layer, font.raw)
    show(("" as StaticString).cString)
  }

  // The SDK's layer is freed right after this, without reading its text.
  deinit { buffer?.deallocate() }

  /// What it shows, up to a zero. Setting the text can change or free it.
  public var text: UnsafePointer<CChar> { text_layer_get_text(layer) }

  /// Shows text without values in it. This needs no memory for the text.
  public func setText(_ text: StaticString) {
    if text.utf8CodeUnitCount > capacity { return set(text.cString) }
    show(text.cString)
  }

  /// Shows a copy of the text.
  public func setText<let n: Int>(_ text: FixedString<n>) {
    text.withCString { set($0) }
  }

  /// For text written in place, `setText("Steps: \(steps)")`: up to 127 bytes
  /// of it. Use the form with a closure for more.
  @_disfavoredOverload
  public func setText(_ text: FixedString<128>) {
    text.withCString { set($0) }
  }

  /// Shows the text that `build` appends.
  public func setText(_ build: (inout TextBuffer) -> Void) {
    var text = begin()
    build(&text)
    end(&text)
  }

  // Not inlined, nor is end(): the compiler copies the function above for each
  // closure.
  @inline(never)
  private func begin() -> TextBuffer {
    if let buffer { return TextBuffer(buffer, capacity: capacity) }
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: capacity + 1)
    buffer[0] = 0
    self.buffer = buffer
    return TextBuffer(buffer, capacity: capacity)
  }

  @inline(never)
  private func end(_ text: inout TextBuffer) {
    text.finish()
    if text.hasChanged || text_layer_get_text(layer) != text.start {
      text_layer_set_text(layer, text.start)
    }
  }

  /// `format` is that of C's `strftime`: "%H:%M", "%a %d". The text is empty if
  /// it does not fit, or has more than 127 bytes.
  public func setText(_ time: Time, format: StaticString) {
    var tm = time.raw
    var formatted = InlineArray<128, CChar>(repeating: 0)
    withUnsafeMutableBytes(of: &formatted) {
      let start = $0.baseAddress!.assumingMemoryBound(to: CChar.self)
      if strftime(start, min(capacity + 1, 128), format.cString, &tm) == 0 { start[0] = 0 }
      set(start)
    }
  }

  /// For text that is a `String` already. Using `String` makes an app about 15 KB
  /// larger; the other forms do not.
  public func setText(string: String) {
    setText { $0.append(string: string) }
  }

  // Not inlined: every form of text comes here.
  @inline(never)
  private func set(_ text: UnsafePointer<CChar>) {
    setText { $0.append(cString: text) }
  }

  private func show(_ text: UnsafePointer<CChar>) {
    if text_layer_get_text(layer) != text { text_layer_set_text(layer, text) }
  }
}

extension GTextAlignment {
  /// Against the left side.
  public static var left: GTextAlignment { GTextAlignmentLeft }
  /// In the middle.
  public static var center: GTextAlignment { GTextAlignmentCenter }
  /// Against the right side.
  public static var right: GTextAlignment { GTextAlignmentRight }
}

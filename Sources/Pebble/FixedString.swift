/// Text in a fixed amount of memory, for use in place of `String`, which makes
/// an app about 10 KB larger. It needs no heap.
///
///     let text: FixedString<32> = "Steps: \(steps)"
///     label.setText("\(hour):\(minute, digits: 2)")
///
/// `capacity` is in bytes of UTF-8 and includes the zero at the end. Text that
/// does not fit is cut after the last whole character, and what is appended
/// later is dropped.
public struct FixedString<let capacity: Int>: ExpressibleByStringInterpolation, Equatable {
  private var bytes = InlineArray<capacity, UInt8>(repeating: 0)
  private var isCut = false
  /// Without the zero at the end.
  public private(set) var utf8Count = 0

  /// Empty text.
  public init() {}

  /// Text without values in it. `"..."` calls this.
  public init(stringLiteral text: StaticString) { append(text) }

  /// Text with values in it. `"\( )"` calls this.
  public init(stringInterpolation text: StringInterpolation) { self = text.text }

  /// What may be in `\( )`: numbers, `StaticString` and `FixedString`.
  public struct StringInterpolation: StringInterpolationProtocol {
    var text = FixedString()

    public init(literalCapacity: Int, interpolationCount: Int) {}

    public mutating func appendLiteral(_ text: StaticString) { self.text.append(text) }

    /// A text without values in it.
    public mutating func appendInterpolation(_ text: StaticString) { self.text.append(text) }

    /// `digits` is the least number of digits: 5 is "05" with 2.
    public mutating func appendInterpolation(_ number: Int, digits: Int = 1) {
      text.append(number, minimumDigits: digits)
    }

    /// Another text.
    public mutating func appendInterpolation<let n: Int>(_ text: FixedString<n>) {
      self.text.append(text)
    }
  }

  /// There is no text.
  public var isEmpty: Bool { utf8Count == 0 }

  /// Adds text without values in it.
  public mutating func append(_ text: StaticString) { edit { $0.append(text) } }

  /// `minimumDigits` puts zeros in front: 5 is "05" with 2.
  public mutating func append(_ number: Int, minimumDigits: Int = 1) {
    edit { $0.append(number, minimumDigits: minimumDigits) }
  }

  /// Adds text up to its zero byte, such as one from the SDK.
  public mutating func append(cString: UnsafePointer<CChar>) { edit { $0.append(cString: cString) } }

  /// Adds a copy of the text.
  public mutating func append<let n: Int>(_ text: FixedString<n>) { edit { $0.append(text) } }

  /// For the SDK's C functions. The pointer is good only while `body` runs.
  public func withCString<Result>(_ body: (UnsafePointer<CChar>) -> Result) -> Result {
    if capacity == 0 { return body(("" as StaticString).cString) }
    return withUnsafeBytes(of: bytes) {
      body($0.baseAddress!.assumingMemoryBound(to: CChar.self))
    }
  }

  public static func == (a: FixedString, b: FixedString) -> Bool {
    a.withCString { a in b.withCString { strcmp(a, $0) == 0 } }
  }

  private mutating func edit(_ change: (inout TextBuffer) -> Void) {
    if capacity == 0 { return }
    let (length, wasCut) = (utf8Count, isCut)
    (utf8Count, isCut) = withUnsafeMutableBytes(of: &bytes) {
      var buffer = TextBuffer(
        $0.baseAddress!.assumingMemoryBound(to: CChar.self), capacity: capacity - 1)
      buffer.length = length
      buffer.isCut = wasCut
      change(&buffer)
      buffer.finish()
      return (buffer.length, buffer.isCut)
    }
  }
}

/// Builds text in a fixed amount of memory. Text that does not fit is cut
/// after the last whole character, and what is appended later is dropped.
public struct TextBuffer {
  private let start: UnsafeMutablePointer<CChar>
  /// Bytes for text, without the zero at the end.
  private let capacity: Int
  var length = 0
  var isCut = false

  init(_ start: UnsafeMutablePointer<CChar>, capacity: Int) {
    self.start = start
    self.capacity = capacity
  }

  func finish() { start[length] = 0 }

  private mutating func append(byte: UInt8) {
    if isCut { return }
    if length < capacity {
      start[length] = CChar(bitPattern: byte)
      length += 1
      return
    }
    isCut = true
    func continues(_ byte: UInt8) -> Bool { byte & 0b1100_0000 == 0b1000_0000 }
    guard continues(byte) else { return }
    // The last character here goes on with `byte`: take it out.
    while length > 0 {
      length -= 1
      if !continues(UInt8(bitPattern: start[length])) { break }
    }
  }

  public mutating func append(_ text: StaticString) { append(cString: text.cString) }

  public mutating func append(cString: UnsafePointer<CChar>) {
    var next = cString
    while next.pointee != 0 && !isCut {
      append(byte: UInt8(bitPattern: next.pointee))
      next += 1
    }
  }

  public mutating func append(_ number: Int, minimumDigits: Int = 1) {
    if number < 0 { append(byte: UInt8(ascii: "-")) }
    var digits = 1
    var unit: UInt = 1
    while number.magnitude / unit >= 10 {
      unit *= 10
      digits += 1
    }
    while digits < minimumDigits && !isCut {
      append(byte: UInt8(ascii: "0"))
      digits += 1
    }
    while unit > 0 {
      append(byte: UInt8(ascii: "0") + UInt8(truncatingIfNeeded: number.magnitude / unit % 10))
      unit /= 10
    }
  }

  public mutating func append<let n: Int>(_ text: FixedString<n>) {
    text.withCString { append(cString: $0) }
  }

  mutating func append(string: String) {
    for byte in string.utf8 { append(byte: byte) }
  }
}

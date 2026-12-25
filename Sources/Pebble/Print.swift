import CPebble

// Swift's print() hands its text to C's putchar(), a byte at a time. This
// gathers the bytes and writes each line to the log.

/// The log drops what a message has after 87 bytes. Longer lines are split here
/// instead.
private let longestLine = 80
nonisolated(unsafe) private var line = InlineArray<81, UInt8>(repeating: 0)
nonisolated(unsafe) private var length = 0

@c(putchar)
public func pebblePutCharacter(_ character: Int32) -> Int32 {
  let byte = UInt8(truncatingIfNeeded: character)
  if byte == UInt8(ascii: "\n") {
    writeLine()
    return character
  }
  // Split before a character that might not fit whole: it has up to 4 bytes.
  let isInsideCharacter = byte & 0b1100_0000 == 0b1000_0000
  if length >= (isInsideCharacter ? longestLine : longestLine - 3) { writeLine() }
  line[length] = byte
  length += 1
  return character
}

private func writeLine() {
  line[length] = 0
  length = 0
  withUnsafeBytes(of: &line) {
    pebble_swift_log(
      UInt8(APP_LOG_LEVEL_INFO.rawValue), ("print" as StaticString).cString, 0,
      $0.baseAddress!.assumingMemoryBound(to: CChar.self))
  }
}

/// Writes to the log that `pebble logs` shows. This one takes text with values
/// in it, `print("steps: \(steps)")`, without `String`: up to 127 bytes.
///
/// `file` only has Swift prefer its own `print` for text without values.
public func print(
  _ text: FixedString<128>, terminator: StaticString = "\n", file: StaticString = #fileID
) {
  text.withCString { printCharacters($0) }
  printCharacters(terminator.cString)
}

/// Writes text to the log that `pebble logs` shows.
public func print<let n: Int>(_ text: FixedString<n>, terminator: StaticString = "\n") {
  text.withCString { printCharacters($0) }
  printCharacters(terminator.cString)
}

/// Ends the line.
public func print() { writeLine() }

private func printCharacters(_ text: UnsafePointer<CChar>) {
  var next = text
  while next.pointee != 0 {
    _ = pebblePutCharacter(Int32(UInt8(bitPattern: next.pointee)))
    next += 1
  }
}

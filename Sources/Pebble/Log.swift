extension StaticString {
  /// Literals end in a zero, which C needs.
  var cString: UnsafePointer<CChar> {
    UnsafeRawPointer(utf8Start).assumingMemoryBound(to: CChar.self)
  }
}

/// Writes to the log that `pebble logs` shows.
public func log(_ message: StaticString, file: StaticString = #fileID, line: Int = #line) {
  pebble_swift_log(UInt8(APP_LOG_LEVEL_INFO.rawValue), file.cString, Int32(line), message.cString)
}

/// Writes a label and a number to the log: `log("steps:", 42)`.
public func log(
  _ label: StaticString, _ value: Int, file: StaticString = #fileID, line: Int = #line
) {
  pebble_swift_log_int(
    UInt8(APP_LOG_LEVEL_INFO.rawValue), file.cString, Int32(line), label.cString, Int32(value))
}

/// For `log("steps: \(steps)")`: the watch cuts messages after 87 bytes,
/// where `print` goes on in another line.
@_disfavoredOverload
public func log(_ message: FixedString<128>, file: StaticString = #fileID, line: Int = #line) {
  message.withCString {
    pebble_swift_log(UInt8(APP_LOG_LEVEL_INFO.rawValue), file.cString, Int32(line), $0)
  }
}

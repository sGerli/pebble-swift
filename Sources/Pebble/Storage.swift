/// Values the watch keeps when the app is closed, by a number the app picks.
/// Reading or writing takes much longer than using a variable, so read a value
/// once, and set it only when it changes.
///
/// Reading gives nil if there is no value. Read a value as the type it was set
/// as: the watch stores only its bytes. Setting gives false if the watch could
/// not store the value.
public enum Storage {
  /// A value set as an `Int`.
  public static func int(_ key: UInt32) -> Int? {
    persist_get_size(key) == MemoryLayout<Int32>.size ? Int(persist_read_int(key)) : nil
  }

  /// A value set as a `Bool`.
  public static func bool(_ key: UInt32) -> Bool? {
    persist_get_size(key) == MemoryLayout<Bool>.size ? persist_read_bool(key) : nil
  }

  /// Text, as a `String`, which makes an app about 15 KB larger.
  public static func string(_ key: UInt32) -> String? {
    withStoredCString(key) { String(cString: $0) }
  }

  /// Cut to fit, like any `FixedString`.
  public static func fixedString<let n: Int>(
    _ key: UInt32, as type: FixedString<n>.Type = FixedString<n>.self
  ) -> FixedString<n>? {
    withStoredCString(key) {
      var text = FixedString<n>()
      text.append(cString: $0)
      return text
    }
  }

  private static func withStoredCString<Result>(
    _ key: UInt32, _ body: (UnsafePointer<CChar>) -> Result
  ) -> Result? {
    let size = Int(persist_get_size(key))
    guard size > 0 else { return nil }
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: size)
    defer { buffer.deallocate() }
    guard persist_read_string(key, buffer, size) >= 0 else { return nil }
    buffer[size - 1] = 0
    return body(buffer)
  }

  /// A struct of numbers and `Bool`s, set with `set(_:value:)`. nil also if what
  /// is stored has another size, as after an update that changed the struct. To
  /// keep reading what older versions of the app stored, do not change the order
  /// or types of its properties.
  public static func value<Value: BitwiseCopyable>(
    _ key: UInt32, as type: Value.Type = Value.self
  ) -> Value? {
    withUnsafeTemporaryAllocation(of: Value.self, capacity: 1) {
      read(key, $0.baseAddress!, MemoryLayout<Value>.size) ? $0[0] : nil
    }
  }

  // These two have what does not depend on the type, to have it only once.
  @inline(never)
  private static func read(_ key: UInt32, _ start: UnsafeMutableRawPointer, _ size: Int) -> Bool {
    Int(persist_get_size(key)) == size && Int(persist_read_data(key, start, size)) == size
  }

  @inline(never)
  private static func write(_ key: UInt32, _ bytes: UnsafeRawBufferPointer) -> Bool {
    bytes.count <= Int(PERSIST_DATA_MAX_LENGTH)
      && Int(persist_write_data(key, bytes.baseAddress, bytes.count)) == bytes.count
  }

  /// Stores a struct of numbers and `Bool`s as it is in memory, at most 256
  /// bytes. Read it as the same type.
  @discardableResult
  public static func set<Value: BitwiseCopyable>(_ key: UInt32, value: Value) -> Bool {
    withUnsafeBytes(of: value) { write(key, $0) }
  }

  /// Stores a number.
  @discardableResult
  public static func set(_ key: UInt32, _ value: Int) -> Bool {
    persist_write_int(key, Int32(value)) >= 0
  }

  /// Stores true or false.
  @discardableResult
  public static func set(_ key: UInt32, _ value: Bool) -> Bool {
    persist_write_bool(key, value) >= 0
  }

  /// At most 255 bytes of UTF-8, without a zero. The system would cut others.
  @discardableResult
  public static func set(_ key: UInt32, _ value: String) -> Bool {
    guard value.utf8.count < Int(PERSIST_STRING_MAX_LENGTH), !value.utf8.contains(0) else { return false }
    return value.withCString { persist_write_string(key, $0) >= 0 }
  }

  /// At most 255 bytes of UTF-8.
  @discardableResult
  public static func set<let n: Int>(_ key: UInt32, _ value: FixedString<n>) -> Bool {
    guard value.utf8Count < Int(PERSIST_STRING_MAX_LENGTH) else { return false }
    return value.withCString { persist_write_string(key, $0) >= 0 }
  }

  /// Does nothing if there is no value.
  public static func remove(_ key: UInt32) { _ = persist_delete(key) }
}

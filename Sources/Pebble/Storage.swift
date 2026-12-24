/// Values the watch keeps when the app is closed, by a number the app picks.
/// Reading gives nil if there is no value. Read a value as the type it was set
/// as: the watch stores only its bytes. Setting gives false if the watch could
/// not store the value.
public enum Storage {
  public static func int(_ key: UInt32) -> Int? {
    persist_get_size(key) == MemoryLayout<Int32>.size ? Int(persist_read_int(key)) : nil
  }

  public static func bool(_ key: UInt32) -> Bool? {
    persist_get_size(key) == MemoryLayout<Bool>.size ? persist_read_bool(key) : nil
  }

  public static func string(_ key: UInt32) -> String? {
    let size = Int(persist_get_size(key))
    guard size > 0 else { return nil }
    let buffer = UnsafeMutablePointer<CChar>.allocate(capacity: size)
    defer { buffer.deallocate() }
    guard persist_read_string(key, buffer, size) >= 0 else { return nil }
    buffer[size - 1] = 0
    return String(cString: buffer)
  }

  @discardableResult
  public static func set(_ key: UInt32, _ value: Int) -> Bool {
    persist_write_int(key, Int32(value)) >= 0
  }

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

  public static func remove(_ key: UInt32) { _ = persist_delete(key) }
}

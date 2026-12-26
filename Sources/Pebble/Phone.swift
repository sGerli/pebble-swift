/// Messages to and from the app's part on the phone, `src/pkjs/index.js`, and the
/// connection with it. The keys are the `messageKeys` of `package.json`.
///
///     Phone.open { message in
///       if let degrees = message.int(MESSAGE_KEY_Temperature) { show(degrees) }
///     }
///     Phone.send { $0.set(MESSAGE_KEY_Request, 1) }
public enum Phone {
  nonisolated(unsafe) private static var receive: ((Message) -> Void)?
  nonisolated(unsafe) private static var result: ((Bool) -> Void)?
  /// One that did not fit. The system does not let go of an outbox without
  /// sending it, so the next message has to start over in it.
  nonisolated(unsafe) private static var unsent: UnsafeMutablePointer<DictionaryIterator>?
  /// The system opens messages only once.
  nonisolated(unsafe) private static var isOpen = false
  nonisolated(unsafe) private static var connection: ((Bool) -> Void)?

  /// Starts receiving and sending. Call it once, at launch: the JavaScript can
  /// send as soon as its `ready` event comes, a moment later.
  ///
  /// `inbox` and `outbox` are the bytes of the largest message each way, and
  /// that much memory is gone for the rest of the app. A message has 1 byte, and
  /// 7 for each key besides its value: a number takes 4, text its bytes and a
  /// zero. A message that does not fit is lost, which the log says with an
  /// `AppMessageResult`.
  ///
  /// Returns false if there is no memory for that.
  // Not inlined, nor are the others: apps would have a copy for each call.
  @discardableResult
  @inline(never)
  public static func open(
    inbox: Int = 256, outbox: Int = 128, onReceive: @escaping (Message) -> Void
  ) -> Bool {
    receive = onReceive
    app_message_register_inbox_received { iterator, _ in
      if let iterator { Phone.receive?(Message(raw: iterator)) }
    }
    app_message_register_inbox_dropped { reason, _ in _ = Phone.report("message lost:", reason) }
    app_message_register_outbox_sent { _, _ in Phone.finish(true) }
    app_message_register_outbox_failed { _, reason, _ in
      Phone.finish(Phone.report(notSent, reason))
    }
    if !isOpen {
      isOpen = report("messages not open:", app_message_open(UInt32(inbox), UInt32(outbox)))
    }
    return isOpen
  }

  /// Sends the values that `build` sets. `onResult` later gets whether the phone
  /// has them.
  ///
  /// Returns false, and does not call `onResult`, if the message cannot be sent:
  /// the last one is still on its way, it does not fit the outbox, or `open` was
  /// not called. The log says which `AppMessageResult` it was.
  @discardableResult
  public static func send(
    _ build: (inout OutgoingMessage) -> Void, onResult: ((Bool) -> Void)? = nil
  ) -> Bool {
    guard let iterator = begin() else { return false }
    var message = OutgoingMessage(raw: iterator)
    build(&message)
    return send(message, onResult)
  }

  @inline(never)
  private static func begin() -> UnsafeMutablePointer<DictionaryIterator>? {
    if let iterator = unsent {
      let start = UnsafeMutableRawPointer(iterator.pointee.dictionary!)
      let size = iterator.pointee.end - UnsafeRawPointer(start)
      dict_write_begin(iterator, start.assumingMemoryBound(to: UInt8.self), UInt16(size))
      unsent = nil
      return iterator
    }
    var iterator: UnsafeMutablePointer<DictionaryIterator>?
    return report(notSent, app_message_outbox_begin(&iterator)) ? iterator : nil
  }

  @inline(never)
  private static func send(_ message: OutgoingMessage, _ onResult: ((Bool) -> Void)?) -> Bool {
    if !message.fits {
      unsent = message.raw
      return report(notSent, APP_MSG_BUFFER_OVERFLOW)
    }
    let sent = report(notSent, app_message_outbox_send())
    if sent { result = onResult }
    return sent
  }

  /// Logs what is not OK. Returns whether it is.
  @inline(never)
  private static func report(_ problem: StaticString, _ result: AppMessageResult) -> Bool {
    if result == APP_MSG_OK { return true }
    log(problem, Int(result.rawValue))
    return false
  }

  /// The watch is connected to the Pebble app on the phone.
  public static var isConnected: Bool { connection_service_peek_pebble_app_connection() }

  /// Calls `action` when the phone connects or disconnects, in place of an
  /// earlier one.
  public static func onConnectionChange(_ action: @escaping (_ isConnected: Bool) -> Void) {
    connection = action
    connection_service_subscribe(
      ConnectionHandlers(
        pebble_app_connection_handler: { Phone.connection?($0) },
        pebblekit_connection_handler: nil))
  }

  /// Ends the calls of `open`, `send` and `onConnectionChange`, and lets go of
  /// their closures. The memory for messages is not given back: a later `open`
  /// uses it again, whatever sizes it asks for.
  public static func stop() {
    app_message_deregister_callbacks()
    connection_service_unsubscribe()
    receive = nil
    result = nil
    connection = nil
  }

  private static func finish(_ succeeded: Bool) {
    let action = result
    // Before the action, which may send again.
    result = nil
    action?(succeeded)
  }
}

private let notSent: StaticString = "message not sent:"

/// A message from the phone. Use it only while the closure of `Phone.open` runs.
public struct Message {
  /// For the SDK's `dict_*` functions.
  public let raw: UnsafeMutablePointer<DictionaryIterator>

  /// The message has a value for the key.
  public func contains(_ key: UInt32) -> Bool { dict_find(raw, key) != nil }

  /// nil if there is no such key, or its value is not a number. JavaScript's
  /// `true` and `false` arrive as 1 and 0.
  public func int(_ key: UInt32) -> Int? {
    var value: Int32 = 0
    return pebble_swift_tuple_int(dict_find(raw, key), &value) ? Int(value) : nil
  }

  /// nil if there is no such key, or its value is not a number. 0 is false.
  public func bool(_ key: UInt32) -> Bool? { int(key).map { $0 != 0 } }

  /// nil if there is no such key, or its value is not text. Cut to fit, like any
  /// `FixedString`.
  public func fixedString<let n: Int>(
    _ key: UInt32, as type: FixedString<n>.Type = FixedString<n>.self
  ) -> FixedString<n>? {
    guard let start = pebble_swift_tuple_string(dict_find(raw, key)) else { return nil }
    var text = FixedString<n>()
    text.append(cString: start)
    return text
  }

  /// The value as it was sent, whatever it is. Copy what you need: the memory is
  /// used again for the next message.
  public func bytes(_ key: UInt32) -> UnsafeRawBufferPointer? {
    guard let tuple = dict_find(raw, key) else { return nil }
    return UnsafeRawBufferPointer(
      start: pebble_swift_tuple_data(tuple), count: Int(tuple.pointee.length))
  }
}

/// A message to the phone, for the closure of `Phone.send`.
public struct OutgoingMessage {
  /// For the SDK's `dict_write_*` functions.
  public let raw: UnsafeMutablePointer<DictionaryIterator>
  var fits = true

  init(raw: UnsafeMutablePointer<DictionaryIterator>) { self.raw = raw }

  /// Adds a number.
  public mutating func set(_ key: UInt32, _ value: Int) {
    check(dict_write_int32(raw, key, Int32(value)))
  }

  /// Adds a 1 or 0.
  public mutating func set(_ key: UInt32, _ value: Bool) {
    check(dict_write_int32(raw, key, value ? 1 : 0))
  }

  /// Adds text.
  public mutating func set(_ key: UInt32, _ value: StaticString) {
    check(dict_write_cstring(raw, key, value.cString))
  }

  /// Adds text.
  public mutating func set<let n: Int>(_ key: UInt32, _ value: FixedString<n>) {
    check(value.withCString { dict_write_cstring(raw, key, $0) })
  }

  /// For text written in place, `set(key, "\(steps) steps")`: up to 127 bytes.
  @_disfavoredOverload
  public mutating func set(_ key: UInt32, _ value: FixedString<128>) {
    check(value.withCString { dict_write_cstring(raw, key, $0) })
  }

  private mutating func check(_ result: DictionaryResult) {
    if result != DICT_OK { fits = false }
  }
}

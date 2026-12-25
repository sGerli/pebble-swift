import Pebble

nonisolated(unsafe) var results = 0
nonisolated(unsafe) var received = 0
nonisolated(unsafe) var changes = 0

func sendAll() {
  let word: FixedString<8> = "héllo"
  let sent = Phone.send({
    $0.set(MESSAGE_KEY_Number, 70_000)
    $0.set(MESSAGE_KEY_Negative, -5)
    $0.set(MESSAGE_KEY_Text, word)
    $0.set(MESSAGE_KEY_Flag, true)
  }, onResult: { check("sent", $0); results += 1 })
  check("send", sent)
  check("one at a time", !Phone.send { $0.set(MESSAGE_KEY_Number, 1) })
}

func receive(_ message: Message) {
  received += 1
  if message.contains(MESSAGE_KEY_Ready) {
    check("ready", message.int(MESSAGE_KEY_Ready) == 1)
    // This has to leave the outbox usable.
    check("does not fit", !Phone.send { for key in 0..<20 { $0.set(UInt32(key), "too much text") } })
    sendAll()
    return
  }
  check("number", message.int(MESSAGE_KEY_Number) == 70_001)
  check("negative number", message.int(MESSAGE_KEY_Negative) == -6)
  check("text", message.fixedString(MESSAGE_KEY_Text, as: FixedString<32>.self) == "héllo!")
  check("text is cut", message.fixedString(MESSAGE_KEY_Text, as: FixedString<3>.self) == "h")
  check("bool", message.bool(MESSAGE_KEY_Flag) == true)
  let bytes = message.bytes(MESSAGE_KEY_Bytes)
  check("bytes", bytes?.count == 3 && bytes?[0] == 1 && bytes?[2] == 255)
  check("missing", message.int(MESSAGE_KEY_Missing) == nil && !message.contains(MESSAGE_KEY_Missing))
  check("other type", message.int(MESSAGE_KEY_Text) == nil
    && message.fixedString(MESSAGE_KEY_Number, as: FixedString<8>.self) == nil)
  Timer.after(milliseconds: 300) {
    check("result", results == 1)
    // The log says that the answer is too large.
    Phone.send { $0.set(MESSAGE_KEY_Large, 1) }
    Timer.after(milliseconds: 1500) {
      check("too large to receive", received == 2)
      // The emulator takes half a minute to disconnect, so that is not tried.
      done()
    }
  }
}

@main struct PhoneTest: PebbleApp {
  func launch() {
    Window().push()
    check("not open", !Phone.send { $0.set(MESSAGE_KEY_Number, 1) })
    check("connected", Phone.isConnected)
    check("open", Phone.open(onReceive: receive))
  }
}

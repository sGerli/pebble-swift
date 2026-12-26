import Pebble

/// Weather from the Pebble app's weather plugin, by way of pkjs/index.js.
@main struct PluginsTest: PebbleApp {
  func launch() {
    Window().push()
    let isOpen = Phone.open { message in
      let celsius = message.int(MESSAGE_KEY_Celsius)
      check("temperature", celsius.map { (-60...60).contains($0) } == true)
      let condition: FixedString<16>? = message.fixedString(MESSAGE_KEY_Condition)
      check("condition", condition.map { $0.utf8Count > 0 } == true)
      done()
    }
    check("open", isOpen)
  }
}

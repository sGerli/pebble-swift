import Pebble

func shows(_ layer: TextLayer, _ expected: StaticString) -> Bool {
  expected.utf8Start.withMemoryRebound(to: CChar.self, capacity: 1) { strcmp(layer.text, $0) == 0 }
}

@main struct Text: PebbleApp {
  func launch() {
    let window = Window()
    let text = TextLayer(frame: window.bounds)
    window.add(text)

    check("empty at first", shows(text, ""))
    text.setText("Hi")
    check("literal", shows(text, "Hi"))
    text.setText {
      $0.append("n=")
      $0.append(-7)
    }
    check("built", shows(text, "n=-7"))
    text.setText { $0.append(5, minimumDigits: 2) }
    check("leading zero", shows(text, "05"))
    text.setText { $0.append(-5, minimumDigits: 2) }
    check("leading zero of a negative", shows(text, "-05"))
    text.setText { $0.append(0) }
    check("zero", shows(text, "0"))
    text.setText { $0.append(Int.min) }
    check("Int.min", shows(text, "-2147483648"))
    text.setText { $0.append(cString: FONT_KEY_GOTHIC_14) }
    check("C string", shows(text, "RESOURCE_ID_GOTHIC_14"))
    let one = 1
    text.setText(string: "a\(one)")
    check("String", shows(text, "a1"))

    let short = TextLayer(frame: window.bounds, capacity: 6)
    short.setText("abcdé!")
    check("cut before a split character", shows(short, "abcd"))
    short.setText("abcdef")
    check("cut", shows(short, "abcde"))
    short.setText("abcé")
    check("exact fit", shows(short, "abcé"))
    short.setText("abé€")
    check("cut in a 3 byte character", shows(short, "abé"))
    short.setText {
      $0.append("abcdé")
      $0.append("f")
    }
    check("nothing after the cut", shows(short, "abcd"))
    let none = TextLayer(frame: window.bounds, capacity: 0)
    none.setText("abc")
    check("no capacity", shows(none, ""))

    text.color = .red
    text.backgroundColor = .clear
    text.alignment = GTextAlignmentCenter
    text.font = .bitham42Bold
    text.setText("Swift é")
    check(
      "properties",
      text.color == .red && text.backgroundColor == .clear && text.font === Font.bitham42Bold
        && text.alignment == GTextAlignmentCenter)

    window.push()
    done()
  }
}

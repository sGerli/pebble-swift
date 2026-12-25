import Pebble

nonisolated(unsafe) var draws = 0

func shows(_ layer: TextLayer, _ expected: StaticString) -> Bool {
  expected.utf8Start.withMemoryRebound(to: CChar.self, capacity: 1) { strcmp(layer.text, $0) == 0 }
}

func heapUse(_ body: () -> Void) -> Int {
  let before = heap_bytes_used()
  body()
  return Int(heap_bytes_used()) - Int(before)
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
      text.color == .red && text.backgroundColor == .clear && text.font.raw == Font.bitham42Bold.raw
        && text.alignment == GTextAlignmentCenter)

    text.alignment = .right
    check("alignment", text.alignment == GTextAlignmentRight)

    let label = TextLayer(frame: window.bounds)
    label.setText("literal")
    check("literal is not copied", heapUse { label.setText("another") } == 0)
    label.setText("\(one) lap")
    check("literal, then built", shows(label, "1 lap"))
    label.setText("literal")
    check("built, then literal", shows(label, "literal"))
    label.setText("\(one) lap")
    check("built again", shows(label, "1 lap"))
    let before = heap_bytes_used()
    do {
      let short = TextLayer(frame: window.bounds)
      short.setText("\(one)")
    }
    check("freed", heap_bytes_used() == before)

    // Anything that changes has the canvas drawn too.
    let canvas = Canvas(frame: window.bounds) { _, _ in draws += 1 }
    window.add(canvas)
    window.add(label)
    label.setText("\(12):\(one)")
    window.push(animated: false)
    Timer.after(milliseconds: 500) {
      let first = draws
      label.setText("\(12):\(one)")
      Timer.after(milliseconds: 300) {
        check("same text is not drawn again", first > 0 && draws == first)
        label.setText("\(13):\(one)")
        Timer.after(milliseconds: 300) {
          check("other text is", draws > first)
          label.setText("13")
          let second = draws
          Timer.after(milliseconds: 300) {
            check("literal is drawn", draws > second && shows(label, "13"))
            done()
          }
        }
      }
    }
  }
}

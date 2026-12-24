import Pebble

func holds<let n: Int>(_ string: FixedString<n>, _ expected: StaticString) -> Bool {
  string.withCString { actual in
    expected.utf8Start.withMemoryRebound(to: CChar.self, capacity: 1) { strcmp(actual, $0) == 0 }
  }
}

@main struct Strings: PebbleApp {
  func launch() {
    let window = Window()
    let label = TextLayer(frame: window.bounds, font: .gothic28Bold)
    window.add(label)
    let steps = 1234
    let (hour, minute) = (9, 5)

    check("empty", holds(FixedString<8>(), "") && FixedString<8>().isEmpty)
    let hello: FixedString<16> = "héllo"
    check("literal", holds(hello, "héllo") && hello.utf8Count == 6 && !hello.isEmpty)
    let text: FixedString<32> = "Steps: \(steps), \(-3)!"
    check("interpolation", holds(text, "Steps: 1234, -3!"))
    let time: FixedString<8> = "\(hour):\(minute, digits: 2)"
    check("digits", holds(time, "9:05"))
    let nested: FixedString<32> = "\(hello) at \(time)"
    check("in another", holds(nested, "héllo at 9:05"))
    let name: StaticString = "Ann"
    let greeting: FixedString<32> = "Hi \(name)"
    check("static string", holds(greeting, "Hi Ann"))

    var built = FixedString<16>()
    built.append("a")
    built.append(1)
    built.append(2, minimumDigits: 3)
    built.append(time)
    check("append", holds(built, "a10029:05"))
    let copy = built
    built.append("!")
    check("copies are separate", holds(copy, "a10029:05") && holds(built, "a10029:05!"))

    let cut: FixedString<6> = "abcdé!"
    check("cut", holds(cut, "abcd"))
    var full: FixedString<6> = "abcdé"
    full.append("z")
    check("nothing after the cut", holds(full, "abcd"))
    let long: FixedString<128> = "0123456789\(steps)"
    let short: FixedString<8> = "\(long)"
    check("longer into shorter", holds(short, "0123456"))
    check("no room", holds(FixedString<1>("abc"), "") && holds(FixedString<0>("abc"), ""))

    let same: FixedString<16> = "h\("é" as StaticString)llo"
    check("equal", hello == same && hello != "hello")

    label.setText("\(steps) steps")
    check("label", strcmp(label.text, "1234 steps") == 0)
    label.setText(text)
    check("label from a value", strcmp(label.text, "Steps: 1234, -3!") == 0)
    label.setText("plain")
    check("label from a literal", strcmp(label.text, "plain") == 0)

    Storage.remove(1)
    check("unset", Storage.fixedString(1, as: FixedString<16>.self) == nil)
    check("stored", Storage.set(1, hello))
    let read: FixedString<16>? = Storage.fixedString(1)
    check("read back", read == hello)
    check("String reads it too", Storage.string(1) == "héllo")
    let small: FixedString<3>? = Storage.fixedString(1)
    check("read into a shorter one", small.map { holds($0, "h") } == true)
    Storage.remove(1)

    log("steps: \(steps)")

    var drawn = false
    window.add(
      Canvas(frame: window.bounds) { g, bounds in
        g.text("\(steps) drawn", in: bounds.inset(by: 60), font: .gothic18Bold, color: .black)
        if !drawn {
          drawn = true
          check("drawn", true)
          done()
        }
      })
    window.push()
  }
}

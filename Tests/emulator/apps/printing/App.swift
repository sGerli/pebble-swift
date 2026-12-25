import Pebble

// run.py compares the log with expected.txt.
@main struct Printing: PebbleApp {
  func launch() {
    Window().push()
    let steps = 1234
    print("plain")
    print("steps: \(steps)")
    print("héllo")
    print(steps)
    print(-5 as Int8)
    print(true)
    print()
    let fixed: FixedString<16> = "fixed \(steps)"
    print(fixed)
    let name: StaticString = "static"
    print(name)
    print("one ", terminator: "")
    print("line \(2)", terminator: "")
    print()
    print("two\nlines")
    let string = "a String \(steps)"
    print(string)
    print("01234567890123456789012345678901234567890123456789012345678901234567890123456é012345678")
    check("printed", true)
    done()
  }
}

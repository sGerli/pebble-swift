import Pebble

struct Settings: BitwiseCopyable, Equatable {
  var steps: Int32 = 0
  var isDark = false
  var ratio: UInt16 = 0
}

struct Large: BitwiseCopyable {
  var bytes = InlineArray<257, UInt8>(repeating: 0)
}

@main struct StorageTest: PebbleApp {
  func launch() {
    Window().push()
    for key: UInt32 in 1...7 { Storage.remove(key) }

    check("unset int", Storage.int(1) == nil)
    check("unset bool", Storage.bool(1) == nil)
    check("unset string", Storage.string(1) == nil)

    check("set int", Storage.set(1, -5))
    check("int", Storage.int(1) == -5)
    check("set bool", Storage.set(2, false))
    check("bool", Storage.bool(2) == false)
    check("set string", Storage.set(3, "héllo"))
    check("string", Storage.string(3) == "héllo")
    check("empty string", Storage.set(4, "") && Storage.string(4) == "")
    check("other type", Storage.int(3) == nil && Storage.bool(1) == nil)

    let long = String(repeating: "x", count: 300)
    check("too long", !Storage.set(3, long))
    check("zero inside", !Storage.set(3, "a\0b"))
    check("old value stays", Storage.string(3) == "héllo")
    let longest = String(repeating: "y", count: 255)
    check("longest", Storage.set(5, longest) && Storage.string(5) == longest)
    check("one more", !Storage.set(5, longest + "y"))

    let settings = Settings(steps: -70_000, isDark: true, ratio: 7)
    check("unset struct", Storage.value(6, as: Settings.self) == nil)
    check("set struct", Storage.set(6, value: settings))
    check("struct", Storage.value(6) == settings)
    check("struct of another size", Storage.value(6, as: Int32.self) == nil && Storage.value(5, as: Settings.self) == nil)
    check("struct too large", !Storage.set(7, value: Large()) && Storage.value(7, as: Large.self) == nil)

    Storage.remove(1)
    check("removed", Storage.int(1) == nil)
    done()
  }
}

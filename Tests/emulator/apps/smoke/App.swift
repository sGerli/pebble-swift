import Pebble

// The parts of Swift that need relocated pointers, the heap or the runtime.

class Animal {
  func legs() -> Int { 0 }
}
final class Dog: Animal {
  override func legs() -> Int { 4 }
}
final class Bird: Animal {
  override func legs() -> Int { 2 }
}

protocol Shape {
  func area() -> Int
}
struct Square: Shape {
  let side: Int
  func area() -> Int { side * side }
}
struct Strip: Shape {
  let length: Int
  func area() -> Int { length }
}

nonisolated(unsafe) var freed = 0
final class Tracked {
  deinit { freed += 1 }
}

@inline(never) func shapes(_ n: Int) -> [any Shape] { [Square(side: n), Strip(length: n)] }
@inline(never) func animals() -> [Animal] { [Dog(), Bird(), Animal()] }
@inline(never) func adder(_ n: Int) -> (Int) -> Int { { $0 + n } }

@main struct Smoke: PebbleApp {
  func launch() {
    window_stack_push(window_create(), false)

    check("overrides", animals().reduce(0) { $0 + $1.legs() } == 6)
    check("existentials", shapes(3).reduce(0) { $0 + $1.area() } == 12)
    check("closures", adder(5)(2) == 7)

    var numbers: [Int] = []
    for i in 0..<200 { numbers.append(i) }
    check("array growth", numbers.reduce(0, +) == 19900)

    let seven = numbers[7]
    check("string interpolation", "n=\(seven)" == "n=7")
    check("strings differ", "n=\(seven)" != "n=8")
    let accented = "h\(seven)é"
    check("non-ASCII strings", accented == "h7é" && accented != "h7è")
    check("character count", accented.count == 3)
    check("newline literal", "a\nb".utf8.count == 3)

    var byNumber: [Int: Int] = [:]
    var byName: [String: Int] = [:]
    for i in 0..<20 {
      byNumber[i] = i * i
      byName["k\(i)"] = i
    }
    check("dictionaries", byNumber[9] == 81 && byName["k12"] == 12 && byName["k20"] == nil)

    do {
      let tracked = Tracked()
      withExtendedLifetime(tracked) {}
    }
    check("deinit", freed == 1)
    done()
  }
}

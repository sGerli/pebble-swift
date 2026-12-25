import Pebble

nonisolated(unsafe) var layersFreed = 0
nonisolated(unsafe) var windowsFreed = 0
nonisolated(unsafe) var appeared = 0
nonisolated(unsafe) var disappeared = 0
nonisolated(unsafe) var closed = 0
nonisolated(unsafe) var round = 0
nonisolated(unsafe) var heapBefore = 0
nonisolated(unsafe) var second: Window?
nonisolated(unsafe) var bottom: Window?

final class CountedLayer: Layer {
  deinit { layersFreed += 1 }
}

/// Freed with the window whose handler holds it.
final class Token {
  deinit { windowsFreed += 1 }
}

func after(_ milliseconds: UInt32, _ callback: @escaping @convention(c) (UnsafeMutableRawPointer?) -> Void) {
  _ = app_timer_register(milliseconds, callback, nil)
}

func pushSecond(animated: Bool) {
  let window = Window()
  let layer = CountedLayer(frame: window.bounds)
  let inner = CountedLayer(frame: window.bounds.inset(by: 10))
  layer.add(inner)
  window.add(layer)
  window.add(TextLayer(frame: window.bounds))
  let token = Token()
  window.onAppear = { appeared += 1 }
  window.onDisappear = { disappeared += 1 }
  window.onClose = {
    closed += 1
    withExtendedLifetime(token) {}
  }
  window.push(animated: animated)
  second = window
}

func popSecond(animated: Bool) {
  second?.pop(animated: animated)
  second = nil
}

func tryLayers(_ window: Window) {
  do {
    let layer = Layer(frame: GRect(x: 1, y: 2, width: 30, height: 40))
    check("frame", layer.frame == GRect(x: 1, y: 2, width: 30, height: 40))
    check("bounds", layer.bounds == GRect(x: 0, y: 0, width: 30, height: 40))
    layer.frame = GRect(x: 5, y: 6, width: 7, height: 8)
    check("moved", layer.frame == GRect(x: 5, y: 6, width: 7, height: 8))
    layer.isHidden = true
    check("hidden", layer.isHidden && layer_get_hidden(layer.raw))
    // Twice is the same as once.
    window.add(layer)
    window.add(layer)
    check("in a window", layer_get_window(layer.raw) == window.raw)
    let other = Layer(frame: window.bounds)
    other.add(layer)
    check("moved to another parent", layer_get_window(layer.raw) == nil)
    layer.removeFromParent()
    layer.removeFromParent()
    do {
      let parent = Layer(frame: window.bounds)
      parent.add(layer)
    }
    layer.removeFromParent()
    check("outlives its parent", layer.frame.size.w == 7)
  }
}

@main struct Windows: PebbleApp {
  func launch() {
    let window = Window()
    bottom = window
    window.backgroundColor = .black
    check("window colour", window.backgroundColor == .black)
    check("window bounds", window.bounds.size.w >= 144 && window.bounds.origin == GPoint(x: 0, y: 0))
    window.push(animated: false)
    // What the first use of an array or font allocates is not a leak.
    pushSecond(animated: false)
    after(200) { _ in
      popSecond(animated: false)
      after(200) { _ in
        layersFreed = 0
        windowsFreed = 0
        closed = 0
        appeared = 0
        disappeared = 0
        heapBefore = heap_bytes_used()
        pushSecond(animated: true)
        after(1000) { _ in
          check("appeared", appeared == 1 && disappeared == 0 && closed == 0)
          popSecond(animated: true)
          after(1000) { _ in
            check("closed once", closed == 1 && disappeared == 1)
            check("window freed", windowsFreed == 1)
            check("layers of the window freed", layersFreed == 2)
            check("heap as before", heap_bytes_used() == heapBefore)
            again()
          }
        }
      }
    }
    // The first time also grows the window's list of layers, which it keeps.
    tryLayers(window)
    let before = heap_bytes_used()
    tryLayers(window)
    check("layers freed", heap_bytes_used() == before)
  }
}

func again() {
  pushSecond(animated: false)
  after(50) { _ in
    popSecond(animated: false)
    after(50) { _ in
      round += 1
      if round < 20 { return again() }
      check("20 times", closed == 21 && windowsFreed == 21 && layersFreed == 42)
      check("heap does not grow", heap_bytes_used() == heapBefore)
      reopen()
    }
  }
}

/// A window that opens itself again when it is closed.
func reopen() {
  windowsFreed = 0
  do {
    let window = Window()
    let token = Token()
    window.onClose = {
      window.push(animated: false)
      withExtendedLifetime(token) {}
    }
    window.push(animated: false)
    second = window
  }
  after(100) { _ in
    popSecond(animated: false)
    after(100) { _ in
      check("open again", window_stack_get_top_window() != bottom?.raw)
      window_stack_pop(false)
      after(100) { _ in
        check("heap after opening again", heap_bytes_used() == heapBefore && windowsFreed == 1)
        done()
      }
    }
  }
}

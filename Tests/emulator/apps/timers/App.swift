import Pebble

nonisolated(unsafe) var fired = 0
nonisolated(unsafe) var repeated = 0
nonisolated(unsafe) var tokensFreed = 0
nonisolated(unsafe) var layersFreed = 0
nonisolated(unsafe) var steps = 0
nonisolated(unsafe) var last = 0
nonisolated(unsafe) var isInOrder = true
nonisolated(unsafe) var ends = 0
nonisolated(unsafe) var stops = 0
nonisolated(unsafe) var running: Animation?
nonisolated(unsafe) var repeating: Timer?

/// Freed with the closure that holds it.
final class Token {
  deinit { tokensFreed += 1 }
}

final class AnimatedLayer: Layer {
  deinit { layersFreed += 1 }
}

func holding(_ token: Token, _ action: @escaping () -> Void) -> () -> Void {
  { withExtendedLifetime(token) { action() } }
}

func finish(_ isFinished: Bool) {
  if isFinished { ends += 1 } else { stops += 1 }
}

func tryTimers(then next: @escaping () -> Void) {
  let once = Timer.after(milliseconds: 50, holding(Token()) { fired += 1 })
  let cancelled = Timer.after(milliseconds: 50, holding(Token()) { check("cancelled timer fires", false) })
  check("active", once.isActive && cancelled.isActive)
  cancelled.cancel()
  cancelled.cancel()
  check("cancelled", !cancelled.isActive)
  repeating = .every(milliseconds: 50, holding(Token()) {
    repeated += 1
    if repeated == 3 { repeating?.cancel() }
  })
  Timer.after(milliseconds: 600) {
    check("once", fired == 1 && !once.isActive)
    check("repeated until cancelled in its action", repeated == 3 && repeating?.isActive == false)
    repeating = nil
    // Though this keeps two of the timers.
    check("closures freed", tokensFreed == 3 && !cancelled.isActive)
    next()
  }
}

func tryAnimations(_ window: Window) {
  check("timers freed", tokensFreed == 3)
  check("start", Animation.Progress(raw: 0).value(from: -7, to: 9) == -7)
  let end = Animation.Progress(raw: 65535)
  check("end", end.value(from: -7, to: 9) == 9 && end.value(from: 65535, to: 0) == 0)
  check("half", Animation.Progress(raw: 32768).value(from: 100, to: 0) == 50)

  let token = Token()
  Animation.run(duration: 200, curve: .linear, { progress in
    withExtendedLifetime(token) {}
    steps += 1
    if progress.raw < last { isInOrder = false }
    last = progress.raw
  }, onEnd: finish)

  let target = GRect(x: 20, y: 30, width: 40, height: 50)
  let layer = Layer(frame: GRect(x: 0, y: 0, width: 10, height: 10))
  window.add(layer)
  layer.animate(to: GRect(x: 90, y: 90, width: 1, height: 1), delay: 400)
  layer.animate(to: target, duration: 200, curve: .easeOut)
  let stopped = Layer(frame: target)
  stopped.animate(to: GRect(x: 0, y: 0, width: 1, height: 1), duration: 5000)

  // Nothing else keeps this one.
  AnimatedLayer(frame: target).animate(to: GRect(x: 0, y: 0, width: 1, height: 1), duration: 100)
  check("kept while it moves", layersFreed == 0)
  let other = Token()
  running = .run(duration: 5000, { _ in withExtendedLifetime(other) {} }, onEnd: finish)

  Timer.after(milliseconds: 700) {
    check("frames", steps > 2 && isInOrder)
    check("last frame is the end", last == 65535)
    check("moved", layer.frame == target)
    check("freed after moving", layersFreed == 1)
    stopped.stopAnimating()
    let place = stopped.frame
    check("stopped on the way", place != target && place.size.w > 1)
    check("ended", ends == 1)
    check("still running", running?.isRunning == true)
    running?.stop()
    check("stopped", running?.isRunning == false && stops == 1)
    running?.stop()
    check("stopped once", stops == 1)
    check("closure of a stopped one freed", tokensFreed == 5)
    running = nil
    Timer.after(milliseconds: 100) {
      check("stays there", stopped.frame == place)
      let before = heap_bytes_used()
      for _ in 0..<5 { Animation.run({ _ in }).stop() }
      for _ in 0..<5 { Animation.run(delay: 500, { _ in }).stop() }
      for _ in 0..<5 {
        layer.animate(to: place, delay: 500)
        layer.stopAnimating()
      }
      check("nothing left behind", heap_bytes_used() == before)
      done()
    }
  }
}

@main struct Timers: PebbleApp {
  func launch() {
    let window = Window()
    window.push(animated: false)
    tryTimers { Timer.after(milliseconds: 50) { tryAnimations(window) } }
  }
}

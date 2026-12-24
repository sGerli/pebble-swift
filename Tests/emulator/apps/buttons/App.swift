import Pebble

// Each click checks itself and asks for the next one.

nonisolated(unsafe) var clicks = (up: 0, select: 0, down: 0, back: 0)
nonisolated(unsafe) var replaced = 0
nonisolated(unsafe) var long = 0
nonisolated(unsafe) var closed = 0
nonisolated(unsafe) var freed = 0
nonisolated(unsafe) var bottom: Window?

final class Token {
  deinit { freed += 1 }
}

func counts(_ up: Int, _ select: Int, _ down: Int, _ back: Int) -> Bool {
  clicks == (up, select, down, back)
}

func openSecond() {
  let window = Window()
  let token = Token()
  window.onClose = { closed += 1 }
  window.onClick(.select) {
    window.pop(animated: false)
    // The window is still there for the rest of its handler.
    check("usable after pop", window.bounds.size.w > 0)
    withExtendedLifetime(token) {}
    _ = app_timer_register(500, { _ in
      check("closed once", closed == 1)
      check("freed", freed == 1)
      check("first window did not see it", counts(1, 1, 1, 1))
      openTwice()
    }, nil)
  }
  window.onAppear = { wantClick("select") }
  window.push(animated: false)
}

/// Back closes a window again once the window's own action for it is gone.
func openTwice() {
  let window = Window()
  window.onClick(.back) { window.pop(animated: false) }
  window.onClose = {
    window.onClose = {
      check("back without an action", true)
      done()
    }
    window.onAppear = { wantClick("back") }
    window.push(animated: false)
  }
  window.onAppear = { wantClick("back") }
  window.push(animated: false)
}

@main struct Buttons: PebbleApp {
  func launch() {
    let window = Window()
    bottom = window
    window.onClick(.up) {
      clicks.up += 1
      check("up", counts(1, 0, 0, 0))
      wantClick("select")
    }
    window.onClick(.select) { replaced += 1 }
    window.onClick(.select) {
      clicks.select += 1
      check("select", counts(1, 1, 0, 0))
      check("replaced handler", replaced == 0)
      // Added while the window is on screen.
      bottom?.onClick(.down) {
        clicks.down += 1
        check("down, added later", counts(1, 1, 1, 0))
        wantClick("back")
      }
      wantClick("down")
    }
    window.onClick(.back) {
      clicks.back += 1
      check("back", counts(1, 1, 1, 1))
      wantClick("long up")
    }
    window.onLongClick(.up, after: 400) {
      long += 1
      check("long up", long == 1 && counts(1, 1, 1, 1))
      openSecond()
    }
    window.push(animated: false)
    wantClick("up")
  }
}

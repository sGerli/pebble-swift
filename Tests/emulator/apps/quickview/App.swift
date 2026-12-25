import Pebble

nonisolated(unsafe) var moves = 0

@main struct QuickViewTest: PebbleApp {
  func launch() {
    let window = Window()
    let layer = Layer(frame: window.bounds)
    window.add(layer)
    window.push()
    Timer.after(milliseconds: 1000) {
      check("nothing covered", window.unobstructedBounds == window.bounds)
      QuickView.onChange { area, hasArrived in
        moves += 1
        switch moves {
        case 1:
          check("begins", !hasArrived && area.size.h < window.bounds.size.h)
        case 2:
          check("arrived", hasArrived && area == window.unobstructedBounds)
          check("layer", layer.unobstructedBounds == area)
          want("emu-set-timeline-quick-view off")
        case 3:
          check("leaves", !hasArrived && area == window.bounds)
        default:
          check("gone", hasArrived && window.unobstructedBounds == window.bounds)
          QuickView.stop()
          done()
        }
      }
      want("emu-set-timeline-quick-view on")
    }
  }
}

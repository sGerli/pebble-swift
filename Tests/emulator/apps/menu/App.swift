import Pebble

nonisolated(unsafe) var rows = 20
nonisolated(unsafe) var drawn = 0
nonisolated(unsafe) var highlighted = -1
nonisolated(unsafe) var tokensFreed = 0
nonisolated(unsafe) var step = 0

final class Token {
  deinit { tokensFreed += 1 }
}

func makeMenu(in window: Window) -> MenuLayer {
  let token = Token()
  let menu = MenuLayer(frame: window.bounds, count: { rows }) { row, cell in
    drawn = max(drawn, row)
    if cell.isHighlighted { highlighted = row }
    cell.setTitle("Row \(row)")
    if row == 1 { cell.setSubtitle("below") }
    withExtendedLifetime(token) {}
  }
  window.add(menu)
  menu.takeButtons(of: window)
  return menu
}

@main struct MenuTest: PebbleApp {
  func launch() {
    Window().push(animated: false)
    let window = Window()
    let menu = makeMenu(in: window)
    menu.setHighlight(background: .black, text: .white)
    menu.onSelect = { row in
      step += 1
      if step == 1 {
        check("select", row == 1)
        check("only visible rows are drawn", drawn > 0 && drawn < 12)
        check("highlighted", highlighted == 1)
        wantClick("long select")
      }
    }
    menu.onLongSelect = { row in
      check("long select", row == 1)
      window_stack_pop(false)
    }
    window.onClose = {
      Timer.after(milliseconds: 300) {
        check("freed", tokensFreed == 1)
        done()
      }
    }
    window.push(animated: false)
    menu.selectedRow = 15
    check("selected row", menu.selectedRow == 15)
    rows = 3
    menu.reload()
    menu.selectedRow = 0
    drawn = 0
    Timer.after(milliseconds: 500) {
      wantClick("down")
      Timer.after(milliseconds: 1500) { wantClick("select") }
    }
  }
}

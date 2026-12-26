import Pebble

// A menu shares the buttons with the window's own actions.

nonisolated(unsafe) var backs = 0
nonisolated(unsafe) var selected = -1
nonisolated(unsafe) var ownSelects = 0
nonisolated(unsafe) var staleClicks = 0
nonisolated(unsafe) var tokensFreed = 0

final class Token {
  deinit { tokensFreed += 1 }
}

func makeMenu(in window: Window) -> MenuLayer {
  let token = Token()
  let menu = MenuLayer(frame: window.bounds, count: { 5 }) { row, cell in
    cell.setTitle("Row \(row)")
    withExtendedLifetime(token) {}
  }
  menu.onSelect = { selected = $0 }
  window.add(menu)
  return menu
}

/// Clicks the buttons one after the other, then goes on.
func click(_ first: StaticString, _ second: StaticString, then action: @escaping () -> Void) {
  wantClick(first)
  Timer.after(milliseconds: 1500) {
    wantClick(second)
    Timer.after(milliseconds: 1500, action)
  }
}

@main struct MenuButtonsTest: PebbleApp {
  func launch() {
    Window().push(animated: false)
    let window = Window()
    var menu: MenuLayer? = makeMenu(in: window)
    window.onClick(.back) { backs += 1 }
    window.onClick(.up) { staleClicks += 1 }
    window.onLongClick(.down) { staleClicks += 1 }
    menu?.takeButtons(of: window)
    window.onClose = {
      Timer.after(milliseconds: 300) {
        check("freed", tokensFreed == 1)
        done()
      }
    }
    window.push(animated: false)

    Timer.after(milliseconds: 500) {
      click("down", "back") {
        check("back set before the menu", backs == 1)
        check("menu moves", menu?.selectedRow == 1)
        click("up", "select") {
          check("menu moves up", menu?.selectedRow == 0 && staleClicks == 0)
          check("menu selects", selected == 0)
          window.onClick(.select) { ownSelects += 1 }
          click("down", "select") {
            check("still moves", menu?.selectedRow == 1)
            check("select set after the menu", ownSelects == 1 && selected == 0)
            menu?.removeFromParent()
            menu = nil
            click("down", "up") {
              check("buttons after the menu is gone", true)
              window.pop(animated: false)
            }
          }
        }
      }
    }
  }
}

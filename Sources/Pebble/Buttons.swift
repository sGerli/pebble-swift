/// The watch's buttons.
public enum Button: UInt8 {
  case back, up, select, down

  var id: ButtonId { ButtonId(rawValue: rawValue) }
}

/// What a window does for a button, in a linked list.
final class ButtonAction {
  let button: Button
  /// How long to hold the button, or nil for a click.
  let delay: UInt16?
  /// Clicks go on while the button is held down.
  let repeats: Bool
  let run: () -> Void
  var next: ButtonAction?

  init(_ button: Button, delay: UInt16?, repeats: Bool = false, run: @escaping () -> Void) {
    self.button = button
    self.delay = delay
    self.repeats = repeats
    self.run = run
  }
}

extension Window {
  /// Runs `action` when the button is clicked in this window, in place of an
  /// earlier one. An action for `.back` replaces going back; use `pop()`.
  public func onClick(_ button: Button, _ action: @escaping () -> Void) {
    set(ButtonAction(button, delay: nil, run: action))
  }

  /// Runs `action` when the button is held down. The system keeps holding down
  /// `.back` for itself, so that never runs.
  public func onLongClick(
    _ button: Button, after milliseconds: Int = 500, _ action: @escaping () -> Void
  ) {
    if button == .back { return }
    set(ButtonAction(button, delay: UInt16(clamping: milliseconds), run: action))
  }

  /// Drops the actions of all buttons but back.
  func dropActionsBesidesBack() {
    var action = buttons
    while let other = action, other.button != .back { action = other.next }
    // Back has only one: it has no long click.
    action?.next = nil
    buttons = action
  }

  func set(_ new: ButtonAction) {
    if new.button == .back { hasTakenBack = true }
    new.next = buttons
    buttons = new
    var last = new
    while let action = last.next {
      if action.button == new.button && (action.delay == nil) == (new.delay == nil) {
        last.next = action.next
        break
      }
      last = action
    }

    // Setting it again has the system ask again, if the window is showing.
    window_set_click_config_provider_with_context(
      raw,
      { context in
        let window = Window.from(context: context)
        if window.hasTakenBack {
          window_single_click_subscribe(Button.back.id) { Window.from(context: $1).pop() }
        }
        // An action for back takes the place of that.
        var next = window.buttons
        while let action = next {
          if let delay = action.delay {
            window_long_click_subscribe(
              action.button.id, delay,
              { Window.from(context: $1).run($0, isLong: true) }, nil)
          } else if action.repeats {
            window_single_repeating_click_subscribe(action.button.id, 100) {
              Window.from(context: $1).run($0, isLong: false)
            }
          } else {
            window_single_click_subscribe(action.button.id) {
              Window.from(context: $1).run($0, isLong: false)
            }
          }
          next = action.next
        }
      }, Unmanaged.passUnretained(self).toOpaque())
  }

  private static func from(context: UnsafeMutableRawPointer?) -> Window {
    Unmanaged<Window>.fromOpaque(context!).takeUnretainedValue()
  }

  private func run(_ recognizer: ClickRecognizerRef?, isLong: Bool) {
    let button = click_recognizer_get_button_id(recognizer)
    var next = buttons
    while let action = next, action.button.id != button || (action.delay != nil) != isLong {
      next = action.next
    }
    // The action may close the window, which frees both.
    withExtendedLifetime((self, next)) { next?.run() }
  }
}

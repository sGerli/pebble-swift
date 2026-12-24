public enum Button: UInt8 {
  case back, up, select, down

  var id: ButtonId { ButtonId(rawValue: rawValue) }
}

/// What a window's buttons do.
struct ButtonActions {
  var click: (() -> Void)?
  var longClick: (() -> Void)?
  var delay: UInt16 = 0
}

extension Window {
  /// Runs `action` when the button is clicked in this window, in place of an
  /// earlier one. An action for `.back` replaces going back; use `pop()`.
  public func onClick(_ button: Button, _ action: @escaping () -> Void) {
    buttons[Int(button.rawValue)].click = action
    configureButtons()
  }

  /// Runs `action` when the button is held down. The system keeps holding down
  /// `.back` for itself, so that never runs.
  public func onLongClick(
    _ button: Button, after milliseconds: Int = 500, _ action: @escaping () -> Void
  ) {
    buttons[Int(button.rawValue)].longClick = action
    buttons[Int(button.rawValue)].delay = UInt16(clamping: milliseconds)
    configureButtons()
  }

  private func configureButtons() {
    // Setting it again has the system ask again, if the window is showing.
    window_set_click_config_provider_with_context(
      raw,
      { context in
        let window = Window.from(context: context)
        for (index, actions) in window.buttons.enumerated() {
          let button = Button(rawValue: UInt8(index))!
          if actions.click != nil {
            window_single_click_subscribe(button.id) { recognizer, context in
              Window.from(context: context).run(recognizer) { $0.click }
            }
          }
          if actions.longClick != nil && button != .back {
            window_long_click_subscribe(
              button.id, actions.delay,
              { recognizer, context in
                Window.from(context: context).run(recognizer) { $0.longClick }
              }, nil)
          }
        }
      }, Unmanaged.passUnretained(self).toOpaque())
  }

  private static func from(context: UnsafeMutableRawPointer?) -> Window {
    Unmanaged<Window>.fromOpaque(context!).takeUnretainedValue()
  }

  private func run(_ recognizer: ClickRecognizerRef?, _ action: (ButtonActions) -> (() -> Void)?) {
    let actions = buttons[Int(click_recognizer_get_button_id(recognizer).rawValue)]
    // The action may close the window, which frees it.
    withExtendedLifetime(self) { action(actions)?() }
  }
}

@_exported import CPebble

/// An app or watchface. Mark the type that conforms with `@main`.
public protocol PebbleApp {
  /// Runs before `launch`. An app without properties, or with values for all
  /// of them, has this already.
  init()

  /// Called once when the app starts. Push the first window here; the app
  /// exits when no window is left.
  func launch()
}

extension PebbleApp {
  public static func main() {
    let app = Self()
    app.launch()
    app_event_loop()
    withExtendedLifetime(app) {}
  }
}

@_exported import CPebble

/// An app or watchface. Mark the type that conforms with `@main`.
public protocol PebbleApp {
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

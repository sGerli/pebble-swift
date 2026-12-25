/// The watch's motion sensor.
public enum Accelerometer {
  nonisolated(unsafe) private static var action: (() -> Void)?

  /// Calls `action` when the user taps the watch or flicks their wrist, in place
  /// of an earlier one.
  public static func onTap(_ action: @escaping () -> Void) {
    self.action = action
    accel_tap_service_subscribe { _, _ in Accelerometer.action?() }
  }

  /// Ends the calls of `onTap`.
  public static func stop() {
    accel_tap_service_unsubscribe()
    action = nil
  }
}

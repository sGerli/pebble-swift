/// The watch's battery.
public enum Battery {
  nonisolated(unsafe) private static var action: ((BatteryChargeState) -> Void)?

  /// How full it is, 0 to 100, in steps of 10 on most watches.
  public static var percent: Int { Int(battery_state_service_peek().charge_percent) }

  /// The battery is being charged now.
  public static var isCharging: Bool { battery_state_service_peek().is_charging }

  /// Calls `action` now and when `percent` or `isCharging` changes, in place of
  /// an earlier one.
  public static func onChange(_ action: @escaping (BatteryChargeState) -> Void) {
    self.action = action
    battery_state_service_subscribe { Battery.action?($0) }
    action(battery_state_service_peek())
  }

  /// Ends the calls of `onChange`.
  public static func stop() {
    battery_state_service_unsubscribe()
    action = nil
  }
}

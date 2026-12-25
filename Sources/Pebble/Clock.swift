/// A date and time in the watch's time zone.
public struct Time {
  var raw: tm

  /// 0 to 23.
  public var hour: Int { Int(raw.tm_hour) }
  /// 0 to 59.
  public var minute: Int { Int(raw.tm_min) }
  /// 0 to 59.
  public var second: Int { Int(raw.tm_sec) }
  /// Of the month, 1 to 31.
  public var day: Int { Int(raw.tm_mday) }
  /// 1 to 12.
  public var month: Int { Int(raw.tm_mon) + 1 }
  /// Such as 2026.
  public var year: Int { Int(raw.tm_year) + 1900 }
  /// 0 is Sunday.
  public var weekday: Int { Int(raw.tm_wday) }
}

/// The time, and calls when it changes.
public enum Clock {
  nonisolated(unsafe) private static var tick: ((Time) -> Void)?

  /// The time now.
  public static var now: Time {
    var seconds = time(nil)
    return Time(raw: localtime(&seconds).pointee)
  }

  /// Calls `action` now and at the start of every second. The watch has one
  /// clock service: this replaces the last `everySecond` or `everyMinute`.
  /// Every second uses much more battery than every minute.
  public static func everySecond(_ action: @escaping (Time) -> Void) {
    start(SECOND_UNIT, action)
  }

  /// Calls `action` now and at the start of every minute, in place of the last
  /// `everySecond` or `everyMinute`.
  public static func everyMinute(_ action: @escaping (Time) -> Void) {
    start(MINUTE_UNIT, action)
  }

  /// Ends the calls of `everySecond` or `everyMinute`.
  public static func stop() {
    tick_timer_service_unsubscribe()
    tick = nil
  }

  /// The user set the watch to show 24 hours.
  public static var is24Hour: Bool { clock_is_24h_style() }

  /// Hours and minutes the way the user set the watch to show them.
  public static var hourMinuteFormat: StaticString { clock_is_24h_style() ? "%H:%M" : "%I:%M" }

  private static func start(_ unit: TimeUnits, _ action: @escaping (Time) -> Void) {
    tick = action
    tick_timer_service_subscribe(unit) { time, _ in
      if let time { Clock.tick?(Time(raw: time.pointee)) }
    }
    action(now)
  }
}

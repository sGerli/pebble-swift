/// A date and time in the watch's time zone.
public struct Time {
  var raw: tm

  public var hour: Int { Int(raw.tm_hour) }
  public var minute: Int { Int(raw.tm_min) }
  public var second: Int { Int(raw.tm_sec) }
  public var day: Int { Int(raw.tm_mday) }
  /// 1 to 12.
  public var month: Int { Int(raw.tm_mon) + 1 }
  public var year: Int { Int(raw.tm_year) + 1900 }
  /// 0 is Sunday.
  public var weekday: Int { Int(raw.tm_wday) }
}

public enum Clock {
  nonisolated(unsafe) private static var tick: ((Time) -> Void)?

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

  public static func stop() {
    tick_timer_service_unsubscribe()
    tick = nil
  }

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

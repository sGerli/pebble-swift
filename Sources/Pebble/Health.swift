/// What the watch counts about the user. This needs `"health"` in the
/// `capabilities` of `package.json`. Watches without it, such as the original
/// Pebble, have no values.
public enum Health {
  /// What `today` can give.
  public enum Metric {
    /// A number of steps.
    case steps
    /// Seconds.
    case activeTime
    /// Meters walked.
    case distance
    /// Seconds. Sleep of last night counts for today.
    case sleep
    /// Seconds.
    case deepSleep
    /// Kilocalories, besides those of `restingEnergy`.
    case activeEnergy
    /// Kilocalories.
    case restingEnergy

    var raw: HealthMetric {
      switch self {
      case .steps: HealthMetricStepCount
      case .activeTime: HealthMetricActiveSeconds
      case .distance: HealthMetricWalkedDistanceMeters
      case .sleep: HealthMetricSleepSeconds
      case .deepSleep: HealthMetricSleepRestfulSeconds
      case .activeEnergy: HealthMetricActiveKCalories
      case .restingEnergy: HealthMetricRestingKCalories
      }
    }
  }

  nonisolated(unsafe) private static var action: (() -> Void)?

  /// Since midnight. nil if the user does not allow it, or the watch has no
  /// value.
  public static func today(_ metric: Metric) -> Int? {
    #if PBL_HEALTH
    let access = health_service_metric_accessible(metric.raw, time_start_of_today(), time(nil))
    guard access.rawValue & HealthServiceAccessibilityMaskAvailable.rawValue != 0 else {
      return nil
    }
    return Int(health_service_sum_today(metric.raw))
    #else
    return nil
    #endif
  }

  /// Beats per minute, at most 15 minutes old. nil if the watch does not know.
  public static var heartRate: Int? {
    #if PBL_HEALTH
    let rate = Int(health_service_peek_current_value(HealthMetricHeartRateBPM))
    return rate > 0 ? rate : nil
    #else
    return nil
    #endif
  }

  /// Calls `action` when there are new values, in place of an earlier one.
  /// Returns false if the watch has none to give.
  @discardableResult
  public static func onChange(_ action: @escaping () -> Void) -> Bool {
    #if PBL_HEALTH
    self.action = action
    return health_service_events_subscribe({ _, _ in Health.action?() }, nil)
    #else
    return false
    #endif
  }

  /// Ends the calls of `onChange`.
  public static func stop() {
    #if PBL_HEALTH
    _ = health_service_events_unsubscribe()
    action = nil
    #endif
  }
}

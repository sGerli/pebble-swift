/// Runs code later, once or again and again.
///
///     Timer.after(milliseconds: 3000) { print("3 seconds later") }
///
/// A timer keeps itself until it has fired or is cancelled, so there is no need
/// to keep it. Without memory for a timer, it is not active and never fires.
/// For the time of day, use `Clock`, which costs less battery.
public final class Timer {
  private var raw: OpaquePointer?
  private let milliseconds: UInt32
  private let repeats: Bool
  // Let go of at the end: it may use an object that keeps the timer.
  private var action: (() -> Void)?

  /// It has not fired yet, or will fire again.
  public var isActive: Bool { raw != nil }

  /// Runs `action` once.
  @discardableResult
  public static func after(milliseconds: Int, _ action: @escaping () -> Void) -> Timer {
    Timer(milliseconds, repeats: false, action)
  }

  /// Runs `action` again and again, the first time after `milliseconds`, until
  /// the timer is cancelled. Often means that the watch rarely sleeps: every
  /// second already uses much more battery than every minute.
  @discardableResult
  public static func every(milliseconds: Int, _ action: @escaping () -> Void) -> Timer {
    Timer(milliseconds, repeats: true, action)
  }

  private init(_ milliseconds: Int, repeats: Bool, _ action: @escaping () -> Void) {
    // 0 would have a repeating timer leave no time for anything else.
    self.milliseconds = UInt32(max(milliseconds, 1))
    self.repeats = repeats
    self.action = action
    start()
  }

  /// Does nothing if the timer is not active.
  public func cancel() {
    guard let raw else { return }
    app_timer_cancel(raw)
    self.raw = nil
    action = nil
    Unmanaged.passUnretained(self).release()
  }

  private func start() {
    raw = app_timer_register(
      milliseconds,
      { context in
        // Takes over what start() retained.
        let timer = Unmanaged<Timer>.fromOpaque(context!).takeRetainedValue()
        timer.raw = nil
        // Before the action, which may cancel it.
        let action = timer.action
        if timer.repeats { timer.start() } else { timer.action = nil }
        action?()
      }, Unmanaged.passUnretained(self).toOpaque())
    if raw != nil { _ = Unmanaged.passRetained(self) } else { action = nil }
  }
}

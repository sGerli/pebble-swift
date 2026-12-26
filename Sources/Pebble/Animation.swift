/// Changes something bit by bit. To move a layer, use `Layer.animate(to:)`.
///
///     Animation.run(duration: 600) { progress in
///       radius = progress.value(from: 0, to: 40)
///       canvas.setNeedsDisplay()
///     }
///
/// An animation keeps itself and its closures until it ends.
public final class Animation {
  /// How far an animation is.
  public struct Progress {
    /// From 0 at the start to 65535 at the end.
    public let raw: Int

    /// For testing what an animation does.
    public init(raw: Int) { self.raw = raw }

    /// The number this far on the way between two others, which may not be more
    /// than 65535 apart.
    public func value(from start: Int, to end: Int) -> Int {
      // Halved, as it would not fit 32 bits.
      start + (end - start) * (raw / 2) / 32767
    }

    /// The rectangle this far on the way between two others.
    public func value(from start: GRect, to end: GRect) -> GRect {
      func between(_ start: Int16, _ end: Int16) -> Int { value(from: Int(start), to: Int(end)) }
      return GRect(
        x: between(start.origin.x, end.origin.x), y: between(start.origin.y, end.origin.y),
        width: between(start.size.w, end.size.w), height: between(start.size.h, end.size.h))
    }
  }

  private var raw: OpaquePointer?
  // Let go of at the end: they may use an object that keeps the animation.
  private var update: ((Progress) -> Void)?
  private var onEnd: ((Bool) -> Void)?

  /// It has not ended. True also while it waits for its delay.
  public var isRunning: Bool { raw != nil }

  /// Calls `update` for every frame, the last time with the end. Times are in
  /// milliseconds. `onEnd` gets false if the animation was stopped early.
  ///
  /// Without memory for an animation, this goes to the end at once.
  @discardableResult
  public static func run(
    duration: Int = 250, delay: Int = 0, curve: AnimationCurve = .easeInOut,
    _ update: @escaping (Progress) -> Void, onEnd: ((Bool) -> Void)? = nil
  ) -> Animation {
    Animation(duration, delay, curve, update, onEnd)
  }

  // Not inlined: it would be copied to every call of run().
  @inline(never)
  private init(
    _ duration: Int, _ delay: Int, _ curve: AnimationCurve,
    _ update: @escaping (Progress) -> Void, _ onEnd: ((Bool) -> Void)?
  ) {
    self.update = update
    self.onEnd = onEnd
    raw = animation_create()
    guard let raw else {
      // Not its argument: the compiler would copy this function for each closure.
      show(65535)
      finish(true)
      return
    }
    // Until end().
    let context = Unmanaged.passRetained(self).toOpaque()
    animation_set_implementation(raw, &implementation)
    schedule(raw, duration, delay, curve, context) { _, isFinished, context in
      Animation.from(context).end(isFinished: isFinished)
    }
  }

  /// Leaves things as they are now. Does nothing if the animation has ended.
  public func stop() {
    guard let raw else { return }
    animation_unschedule(raw)
    // For one that still waits for its delay.
    end(isFinished: false)
  }

  private func end(isFinished: Bool) {
    if raw == nil { return }
    raw = nil
    finish(isFinished)
    Unmanaged.passUnretained(self).release()
  }

  private func finish(_ isFinished: Bool) {
    let action = onEnd
    update = nil
    onEnd = nil
    action?(isFinished)
  }

  fileprivate static func from(_ context: UnsafeMutableRawPointer?) -> Animation {
    Unmanaged<Animation>.fromOpaque(context!).takeUnretainedValue()
  }

  fileprivate func show(_ progress: Int32) {
    // The closure may stop the animation, which frees it.
    withExtendedLifetime(self) { update?(Progress(raw: Int(progress))) }
  }
}

/// The system keeps a pointer to this.
nonisolated(unsafe) private var implementation = AnimationImplementation(
  setup: nil,
  update: { animation, progress in
    Animation.from(animation_get_context(animation)).show(progress)
  },
  teardown: nil)

/// Starts an animation of the system, which frees it after `stopped`.
private func schedule(
  _ animation: OpaquePointer, _ duration: Int, _ delay: Int, _ curve: AnimationCurve,
  _ context: UnsafeMutableRawPointer, stopped: AnimationStoppedHandler
) {
  animation_set_duration(animation, UInt32(max(duration, 0)))
  animation_set_delay(animation, UInt32(max(delay, 0)))
  animation_set_curve(animation, curve)
  animation_set_handlers(animation, AnimationHandlers(started: nil, stopped: stopped), context)
  animation_schedule(animation)
}

extension Layer {
  /// Moves and resizes the layer to `frame`, from where it is now. Times are in
  /// milliseconds. This takes the place of an earlier `animate(to:)` of the same
  /// layer. To know when it ends, use `Animation.run`.
  public final func animate(
    to frame: GRect, duration: Int = 250, delay: Int = 0, curve: AnimationCurve = .easeInOut
  ) {
    stopAnimating()
    var (start, end) = (self.frame, frame)
    guard let animation = property_animation_create_layer_frame(raw, &start, &end) else {
      self.frame = frame
      return
    }
    self.animation = animation
    // The animation keeps the layer until animationEnded().
    let context = Unmanaged.passRetained(self).toOpaque()
    schedule(animation, duration, delay, curve, context) { _, _, context in
      Unmanaged<Layer>.fromOpaque(context!).takeUnretainedValue().animationEnded()
    }
  }

  /// Leaves the layer where `animate(to:)` has it now.
  public final func stopAnimating() {
    guard let animation else { return }
    animation_unschedule(animation)
    // For one that still waits for its delay.
    animationEnded()
  }

  private final func animationEnded() {
    if animation == nil { return }
    animation = nil
    Unmanaged.passUnretained(self).release()
  }
}

extension AnimationCurve {
  /// The same speed from start to end.
  public static var linear: AnimationCurve { AnimationCurveLinear }
  /// Starts slowly.
  public static var easeIn: AnimationCurve { AnimationCurveEaseIn }
  /// Ends slowly.
  public static var easeOut: AnimationCurve { AnimationCurveEaseOut }
  /// Starts and ends slowly.
  public static var easeInOut: AnimationCurve { AnimationCurveEaseInOut }
}

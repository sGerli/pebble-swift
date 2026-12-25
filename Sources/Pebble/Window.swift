/// A screen of the app. While pushed, the system keeps it; after that it is
/// freed when nothing uses it any more.
///
/// A window drops its handlers when it closes, so they can use the window
/// without keeping it forever. Set them again to push the same window again.
public final class Window {
  /// For the SDK's `window_*` functions. It is good as long as this is kept.
  public let raw: OpaquePointer
  private let root: Layer
  private var isKept = false
  var buttons: ButtonAction?
  /// The system stops going back by itself for good once a window has had an
  /// action for `.back`.
  var hasTakenBack = false

  /// The window came to the top, also when one over it closed.
  public var onAppear: (() -> Void)?
  /// The window closed, or another one covers it.
  public var onDisappear: (() -> Void)?
  /// The window was popped and has left the screen.
  public var onClose: (() -> Void)?

  /// Shows where no layer draws.
  public var backgroundColor: GColor8 = .white {
    didSet { window_set_background_color(raw, backgroundColor) }
  }

  /// An empty window. Nothing shows until `push`.
  public init() {
    raw = created(window_create())
    let layer = created(window_get_root_layer(raw))
    root = Layer(raw: layer, object: layer, destroy: nil)
    window_set_user_data(raw, Unmanaged.passUnretained(self).toOpaque())
    window_set_window_handlers(
      raw,
      WindowHandlers(
        load: nil,
        appear: { Window.from($0).run(isAppearing: true) },
        disappear: { Window.from($0).run(isAppearing: false) },
        unload: { Window.from($0).close() }))
  }

  deinit {
    root.removeChildren()
    window_destroy(raw)
  }

  // Not inlined: every app has these, so they are kept small.
  @inline(never)
  private func run(isAppearing: Bool) {
    (isAppearing ? onAppear : onDisappear)?()
  }

  @inline(never)
  private static func from(_ raw: OpaquePointer?) -> Window {
    Unmanaged<Window>.fromOpaque(window_get_user_data(raw)!).takeUnretainedValue()
  }

  /// The whole screen, from 0, 0.
  public var bounds: GRect { root.bounds }

  /// The part of `bounds` that Quick View does not cover. See `QuickView`.
  public var unobstructedBounds: GRect { root.unobstructedBounds }

  /// Puts `layer` on top of the ones already here. The window keeps it.
  public func add(_ layer: Layer) { root.add(layer) }

  /// Shows the window, over the ones already open.
  public func push(animated: Bool = true) {
    if !isKept {
      isKept = true
      _ = Unmanaged.passRetained(self)
    }
    window_stack_push(raw, animated)
  }

  /// Closes this window, also when it is under others.
  public func pop(animated: Bool = true) {
    _ = window_stack_remove(raw, animated)
  }

  private func close() {
    let onClose = onClose
    let wasKept = isKept
    self.onClose = nil
    onAppear = nil
    onDisappear = nil
    buttons = nil
    isKept = false
    // This may push the window again, which keeps it again.
    onClose?()
    if wasKept { Unmanaged.passUnretained(self).release() }
  }
}

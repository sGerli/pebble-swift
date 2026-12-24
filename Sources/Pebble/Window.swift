/// A screen of the app. While pushed, the system keeps it; after that it is
/// freed when nothing uses it any more.
///
/// A handler that uses its own window has to capture it `[unowned window]`, or
/// the two keep each other.
public final class Window {
  public let raw: OpaquePointer
  private let root: Layer
  private var isKept = false

  public var onAppear: (() -> Void)?
  public var onDisappear: (() -> Void)?
  /// The window was popped and has left the screen.
  public var onClose: (() -> Void)?

  public var backgroundColor: GColor8 = .white {
    didSet { window_set_background_color(raw, backgroundColor) }
  }

  public init() {
    raw = created(window_create())
    root = Layer(raw: created(window_get_root_layer(raw)), destroy: nil)
    window_set_user_data(raw, Unmanaged.passUnretained(self).toOpaque())
    window_set_window_handlers(
      raw,
      WindowHandlers(
        load: nil,
        appear: { Window.from($0).onAppear?() },
        disappear: { Window.from($0).onDisappear?() },
        unload: { Window.from($0).close() }))
  }

  deinit {
    root.removeChildren()
    window_destroy(raw)
  }

  private static func from(_ raw: OpaquePointer?) -> Window {
    Unmanaged<Window>.fromOpaque(window_get_user_data(raw)!).takeUnretainedValue()
  }

  public var bounds: GRect { root.bounds }

  public func add(_ layer: Layer) { root.add(layer) }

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
    onClose?()
    guard isKept else { return }
    isKept = false
    Unmanaged.passUnretained(self).release()
  }
}

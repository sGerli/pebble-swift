/// What an SDK create function returned. There is nothing sensible to show
/// without a window or layer, so having no memory for one ends the app.
func created(_ object: OpaquePointer?) -> OpaquePointer {
  guard let object else {
    log("out of memory for a window or layer")
    fatalError()
  }
  return object
}

/// A rectangle on the screen that holds other layers. A layer keeps the layers
/// added to it; it is freed when nothing uses it any more.
open class Layer {
  /// For the SDK's `layer_*` functions. It is good as long as this is kept.
  public final let raw: OpaquePointer
  /// The SDK's object that `raw` belongs to, and what frees it. No closure: it
  /// would take memory in every layer.
  private final let object: OpaquePointer
  private final let destroy: (@convention(c) (OpaquePointer?) -> Void)?
  // A linked list: an Array would add a kilobyte to every app.
  private final var firstChild: Layer?
  private final var nextSibling: Layer?
  private final var parent: Unmanaged<Layer>?
  /// The one of animate(to:) while it runs.
  final var animation: OpaquePointer?

  /// An empty layer, to hold others. Use a `Canvas` to draw.
  public init(frame: GRect) {
    raw = created(layer_create(frame))
    object = raw
    destroy = layer_destroy
  }

  /// `destroy` frees `object`, the SDK's object that `raw` belongs to. nil if
  /// that is not this layer's to free.
  init(
    raw: OpaquePointer, object: OpaquePointer,
    destroy: (@convention(c) (OpaquePointer?) -> Void)?
  ) {
    self.raw = raw
    self.object = object
    self.destroy = destroy
  }

  deinit {
    // The SDK would leave the children pointing at their freed parent.
    removeChildren()
    destroy?(object)
  }

  /// Where the layer is in the one that holds it.
  public final var frame: GRect {
    get { layer_get_frame(raw) }
    set { layer_set_frame(raw, newValue) }
  }

  /// The layer's own coordinates, for what is in it. Another `origin` moves its
  /// contents: what falls outside of `frame` does not show.
  public final var bounds: GRect {
    get { layer_get_bounds(raw) }
    set { layer_set_bounds(raw, newValue) }
  }

  /// The part of `bounds` that Quick View does not cover. See `QuickView`.
  public final var unobstructedBounds: GRect {
    #if PBL_PLATFORM_APLITE
    bounds
    #else
    layer_get_unobstructed_bounds(raw)
    #endif
  }

  /// Also hides the layers in it.
  public final var isHidden: Bool {
    get { layer_get_hidden(raw) }
    set { layer_set_hidden(raw, newValue) }
  }

  /// Puts `layer` on top of the ones already here, taking it out of the layer
  /// it was in.
  public final func add(_ layer: Layer) {
    layer.removeFromParent()
    layer_add_child(raw, layer.raw)
    layer.parent = Unmanaged.passUnretained(self)
    layer.nextSibling = firstChild
    firstChild = layer
  }

  /// Takes the layer off the screen. Does nothing if no layer holds it.
  public final func removeFromParent() {
    guard let parent = parent?.takeUnretainedValue() else { return }
    layer_remove_from_parent(raw)
    self.parent = nil
    var before = parent.firstChild
    if before === self {
      parent.firstChild = nextSibling
    } else {
      while let layer = before, layer.nextSibling !== self { before = layer.nextSibling }
      before?.nextSibling = nextSibling
    }
    nextSibling = nil
  }

  // The deinit of a subclass in the app calls this.
  @usableFromInline final func removeChildren() {
    while let child = firstChild {
      firstChild = child.nextSibling
      child.nextSibling = nil
      child.parent = nil
      layer_remove_from_parent(child.raw)
    }
  }

  /// Has the layer drawn again soon.
  public final func setNeedsDisplay() { layer_mark_dirty(raw) }
}

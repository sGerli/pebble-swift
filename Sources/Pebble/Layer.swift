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
  public let raw: OpaquePointer
  private let destroy: ((OpaquePointer) -> Void)?
  private var children: [Layer] = []
  private var parent: Unmanaged<Layer>?

  public init(frame: GRect) {
    raw = created(layer_create(frame))
    destroy = { layer_destroy($0) }
  }

  /// `destroy` frees the SDK's object that `raw` belongs to. nil if that is not
  /// this layer's to free.
  init(raw: OpaquePointer, destroy: ((OpaquePointer) -> Void)?) {
    self.raw = raw
    self.destroy = destroy
  }

  deinit {
    // The SDK would leave the children pointing at their freed parent.
    removeChildren()
    destroy?(raw)
  }

  public var frame: GRect {
    get { layer_get_frame(raw) }
    set { layer_set_frame(raw, newValue) }
  }

  public var bounds: GRect { layer_get_bounds(raw) }

  public var isHidden: Bool {
    get { layer_get_hidden(raw) }
    set { layer_set_hidden(raw, newValue) }
  }

  /// Puts `layer` on top of the ones already here, taking it out of the layer
  /// it was in.
  public func add(_ layer: Layer) {
    layer.removeFromParent()
    layer_add_child(raw, layer.raw)
    layer.parent = Unmanaged.passUnretained(self)
    children.append(layer)
  }

  public func removeFromParent() {
    guard let parent = parent?.takeUnretainedValue() else { return }
    layer_remove_from_parent(raw)
    self.parent = nil
    parent.children.removeAll { $0 === self }
  }

  // The deinit of a subclass in the app calls this.
  @usableFromInline final func removeChildren() {
    for child in children {
      layer_remove_from_parent(child.raw)
      child.parent = nil
    }
    children = []
  }

  /// Has the layer drawn again soon.
  public func setNeedsDisplay() { layer_mark_dirty(raw) }
}

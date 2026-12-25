/// A layer that the app draws. The system runs `draw` when the layer has to be
/// drawn, with the layer's bounds.
///
/// `draw` runs again whenever anything in the window changes, so prepare what
/// takes long outside of it. Do not use the canvas or its window in `draw`:
/// they would keep each other forever.
public final class Canvas: Layer {
  private let draw: (Graphics, GRect) -> Void

  /// `draw` gets what to draw with, and the layer's bounds.
  public init(frame: GRect, draw: @escaping (Graphics, GRect) -> Void) {
    self.draw = draw
    let size = MemoryLayout<UnsafeMutableRawPointer>.size
    let layer = created(layer_create_with_data(frame, size))
    super.init(raw: layer, object: layer, destroy: layer_destroy)
    layer_get_data(raw).storeBytes(
      of: Unmanaged.passUnretained(self).toOpaque(), as: UnsafeMutableRawPointer.self)
    layer_set_update_proc(raw) { layer, context in
      guard let layer, let context else { return }
      let canvas = layer_get_data(layer).load(as: UnsafeMutableRawPointer.self)
      Unmanaged<Canvas>.fromOpaque(canvas).takeUnretainedValue()
        .draw(Graphics(raw: context), layer_get_bounds(layer))
    }
  }
}

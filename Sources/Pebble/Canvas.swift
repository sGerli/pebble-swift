/// A layer that the app draws. The system runs `draw` when the layer has to be
/// drawn, with the layer's bounds.
public final class Canvas: Layer {
  private let draw: (Graphics, GRect) -> Void

  public init(frame: GRect, draw: @escaping (Graphics, GRect) -> Void) {
    self.draw = draw
    let size = MemoryLayout<UnsafeMutableRawPointer>.size
    super.init(raw: created(layer_create_with_data(frame, size))) { layer_destroy($0) }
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

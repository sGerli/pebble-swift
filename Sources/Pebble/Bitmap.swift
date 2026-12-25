/// An image from the app's resources.
public final class Bitmap {
  /// For the SDK's `gbitmap_*` functions. It is good as long as this is kept.
  public let raw: OpaquePointer

  /// nil if there is no such image, or no memory for it.
  public init?(resource: Int32) {
    guard let raw = gbitmap_create_with_resource(UInt32(bitPattern: resource)) else { return nil }
    self.raw = raw
  }

  deinit { gbitmap_destroy(raw) }

  /// Its size, from 0, 0.
  public var bounds: GRect { gbitmap_get_bounds(raw) }
}

/// Shows a bitmap, which it keeps.
public final class BitmapLayer: Layer {
  private let layer: OpaquePointer

  /// nil shows nothing.
  public var bitmap: Bitmap? {
    didSet { bitmap_layer_set_bitmap(layer, bitmap?.raw) }
  }

  /// The bitmap is in the middle of `frame`, and cut if it is larger.
  public init(frame: GRect, bitmap: Bitmap?) {
    let layer = created(bitmap_layer_create(frame))
    self.layer = layer
    self.bitmap = bitmap
    super.init(
      raw: created(bitmap_layer_get_layer(layer)), object: layer, destroy: bitmap_layer_destroy)
    bitmap_layer_set_bitmap(layer, bitmap?.raw)
  }
}

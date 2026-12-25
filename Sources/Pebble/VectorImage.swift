/// A Pebble Draw Command image from the app's resources: a `.pdc` file that
/// `package.json` lists as `"type": "raw"`. It takes much less memory than a
/// bitmap of the same size. Draw it with `Graphics.draw(_:at:)`.
public final class VectorImage {
  /// For the SDK's `gdraw_command_image_*` functions. It is good as long as this
  /// is kept.
  public let raw: OpaquePointer

  /// nil if the resource is not such an image, or there is no memory for it.
  public init?(resource: Int32) {
    guard let raw = gdraw_command_image_create_with_resource(UInt32(bitPattern: resource)) else {
      return nil
    }
    self.raw = raw
  }

  deinit { gdraw_command_image_destroy(raw) }

  /// Its width and height.
  public var size: GSize { gdraw_command_image_get_bounds_size(raw) }
}

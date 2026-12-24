import CPebble

// The Swift runtime allocates with posix_memalign, which Pebble does not have.
// It asks for 16 bytes for raw buffers without needing them: nothing in an app
// needs more than malloc gives.
@c(posix_memalign)
public func pebbleAlignedAllocate(
  _ result: UnsafeMutablePointer<UnsafeMutableRawPointer?>, _ alignment: Int, _ size: Int
) -> Int32 {
  guard alignment <= 16 else { return 22 }  // EINVAL
  result.pointee = malloc(size)
  guard result.pointee != nil else {
    pebble_swift_log_out_of_memory(size)
    return 12  // ENOMEM
  }
  return 0
}

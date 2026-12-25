extension GColor8: @retroactive Equatable {
  /// The watch's nearest darker colour: it keeps the top 2 bits of each part.
  public init(red: UInt8, green: UInt8, blue: UInt8) {
    self.init(argb: 0b1100_0000 | (red >> 6) << 4 | (green >> 6) << 2 | blue >> 6)
  }

  public static func == (a: GColor8, b: GColor8) -> Bool { a.argb == b.argb }
}

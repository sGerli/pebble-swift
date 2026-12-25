/// What the watch this binary is built for has. For use in expressions; the
/// SDK's defines work too: `#if PBL_MICROPHONE`.
public enum Platform {
  /// The screen has 64 colors. Otherwise black and white.
  public static var isColor: Bool {
    #if PBL_COLOR
    true
    #else
    false
    #endif
  }

  /// The screen is round.
  public static var isRound: Bool {
    #if PBL_ROUND
    true
    #else
    false
    #endif
  }
}

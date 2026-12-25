/// Timeline Quick View, which covers the bottom of a watchface when an event is
/// near. The original Pebble does not have it. `Window.unobstructedBounds` is
/// what it leaves free.
public enum QuickView {
  nonisolated(unsafe) private static var action: ((GRect, Bool) -> Void)?

  /// Calls `action` when Quick View begins to move, and again when it is there,
  /// in place of an earlier one. `area` is the part of the screen that is free
  /// at the end of the move. `hasArrived` is false the first time.
  ///
  /// Quick View may be there already when the app starts: look at
  /// `Window.unobstructedBounds` too.
  public static func onChange(_ action: @escaping (_ area: GRect, _ hasArrived: Bool) -> Void) {
    #if !PBL_PLATFORM_APLITE
    self.action = action
    unobstructed_area_service_subscribe(
      UnobstructedAreaHandlers(
        will_change: { area, _ in
          QuickView.area = area
          QuickView.action?(area, false)
        },
        change: nil,
        did_change: { _ in QuickView.action?(QuickView.area, true) }), nil)
    #endif
  }

  /// Ends the calls of `onChange`.
  public static func stop() {
    #if !PBL_PLATFORM_APLITE
    unobstructed_area_service_unsubscribe()
    action = nil
    #endif
  }

  nonisolated(unsafe) private static var area = GRect()
}

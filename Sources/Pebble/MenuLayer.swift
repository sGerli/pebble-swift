/// A list to scroll through with the up and down buttons. It asks for a row only
/// when it draws it, so a long list takes no more memory than a short one.
///
///     let menu = MenuLayer(frame: window.bounds, count: { 20 }) { row, cell in
///       cell.setTitle("Lap \(row + 1)")
///     }
///     menu.onSelect = { row in print(row) }
///     window.add(menu)
///     menu.takeButtons(of: window)
///
/// Do not use the menu or its window in its closures: they would keep each other
/// forever.
public final class MenuLayer: Layer {
  private let layer: OpaquePointer
  private let count: () -> Int
  private let draw: (Int, inout MenuCell) -> Void
  /// Where cells keep their two texts. Not on the stack, which has little room
  /// left when the system draws a row.
  private let texts: UnsafeMutablePointer<CChar>

  /// The user pressed select on a row.
  public var onSelect: ((_ row: Int) -> Void)?
  /// The user held select down on a row.
  public var onLongSelect: ((_ row: Int) -> Void)?

  /// `count` gives the number of rows, and `draw` says what is in one, whenever
  /// it has to be drawn. Rows count from 0.
  public init(
    frame: GRect, count: @escaping () -> Int,
    draw: @escaping (_ row: Int, _ cell: inout MenuCell) -> Void
  ) {
    let layer = created(menu_layer_create(frame))
    self.layer = layer
    self.count = count
    self.draw = draw
    texts = .allocate(capacity: 2 * MenuCell.textSize)
    super.init(
      raw: created(menu_layer_get_layer(layer)), object: layer, destroy: menu_layer_destroy)
    var callbacks = MenuLayerCallbacks()
    callbacks.get_num_rows = { _, _, context in
      UInt16(clamping: MenuLayer.from(context).count())
    }
    callbacks.draw_row = { graphics, cell, index, context in
      guard let graphics, let cell, let index else { return }
      let menu = MenuLayer.from(context)
      let icon = menu.fill(Int(index.pointee.row), graphics, cell)
      let (title, subtitle) = (menu.texts, menu.texts + MenuCell.textSize)
      if title.pointee == 0 && subtitle.pointee == 0 && icon == nil { return }
      menu_cell_basic_draw(
        graphics, cell, title, subtitle.pointee == 0 ? nil : subtitle, icon?.raw)
    }
    callbacks.select_click = { _, index, context in
      let menu = MenuLayer.from(context)
      withExtendedLifetime(menu) { menu.onSelect?(Int(index!.pointee.row)) }
    }
    callbacks.select_long_click = { _, index, context in
      let menu = MenuLayer.from(context)
      withExtendedLifetime(menu) { menu.onLongSelect?(Int(index!.pointee.row)) }
    }
    menu_layer_set_callbacks(layer, Unmanaged.passUnretained(self).toOpaque(), callbacks)
  }

  // The SDK's menu is freed right after this, without drawing.
  deinit { texts.deallocate() }

  /// Not inlined, so that what `draw` had on the stack is gone when the system
  /// draws the texts.
  @inline(never)
  private func fill(_ row: Int, _ graphics: OpaquePointer, _ raw: OpaquePointer) -> Bitmap? {
    var cell = MenuCell(graphics: Graphics(raw: graphics), raw: raw, texts: texts)
    draw(row, &cell)
    return cell.icon
  }

  /// Has up, down and select of `window` move through the menu, in place of what
  /// `onClick` and `onLongClick` set for them. An action for back stays, and a
  /// later `onClick` takes a button from the menu again.
  ///
  /// The window keeps the menu for this until it closes, also if you take the
  /// menu off the screen before.
  // Not menu_layer_set_click_config_onto_window(): it takes the place of all the
  // window's actions, and leaves the window with a pointer to a freed menu.
  public func takeButtons(of window: Window) {
    window.dropActionsBesidesBack()
    window.set(ButtonAction(.up, delay: nil, repeats: true) { self.move(up: true) })
    window.set(ButtonAction(.down, delay: nil, repeats: true) { self.move(up: false) })
    window.onClick(.select) { self.onSelect?(self.selectedRow) }
    window.onLongClick(.select) { self.onLongSelect?(self.selectedRow) }
  }

  private func move(up: Bool) {
    menu_layer_set_selected_next(layer, up, MenuRowAlignCenter, true)
  }

  /// The row the user is on.
  public var selectedRow: Int {
    get { Int(menu_layer_get_selected_index(layer).row) }
    set {
      menu_layer_set_selected_index(
        layer, MenuIndex(section: 0, row: UInt16(clamping: newValue)), MenuRowAlignCenter, false)
    }
  }

  /// Call this when there are more or fewer rows, or other ones.
  public func reload() { menu_layer_reload_data(layer) }

  /// The colors of the row the user is on, black with white text at first.
  public func setHighlight(background: GColor8, text: GColor8) {
    menu_layer_set_highlight_colors(layer, background, text)
  }

  /// The colors of the other rows, white with black text at first.
  public func setColors(background: GColor8, text: GColor8) {
    menu_layer_set_normal_colors(layer, background, text)
  }

  private static func from(_ context: UnsafeMutableRawPointer?) -> MenuLayer {
    Unmanaged<MenuLayer>.fromOpaque(context!).takeUnretainedValue()
  }
}

/// A row of a `MenuLayer`. Use it only while the menu's `draw` runs.
///
/// Set a title, and perhaps a subtitle and an icon, for a row that looks like
/// those of the system's menus. For another look, set none of them and draw with
/// `graphics`.
public struct MenuCell {
  /// The bytes of each text, with one for the end.
  static let textSize = 64

  /// Draws in the row. Its colors are already those of the row.
  public let graphics: Graphics
  /// For the SDK's `menu_cell_*` functions.
  public let raw: OpaquePointer
  private let texts: UnsafeMutablePointer<CChar>

  /// Shown on the left. Keep it outside of `draw`, so that it is not loaded
  /// each time.
  public var icon: Bitmap?

  init(graphics: Graphics, raw: OpaquePointer, texts: UnsafeMutablePointer<CChar>) {
    self.graphics = graphics
    self.raw = raw
    self.texts = texts
    texts[0] = 0
    texts[MenuCell.textSize] = 0
  }

  /// The row's size, from 0, 0.
  public var bounds: GRect { layer_get_bounds(raw) }

  /// The user is on this row.
  public var isHighlighted: Bool { menu_cell_layer_is_highlighted(raw) }

  /// Large text, up to 63 bytes.
  public func setTitle(_ text: FixedString<64>) { set(0, text) }

  /// Small text under the title, up to 63 bytes. Without it, the title is in the
  /// middle.
  public func setSubtitle(_ text: FixedString<64>) { set(MenuCell.textSize, text) }

  private func set(_ start: Int, _ text: FixedString<64>) {
    text.withCString { _ = strcpy(texts + start, $0) }
  }
}

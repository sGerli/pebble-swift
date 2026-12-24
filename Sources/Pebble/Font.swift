/// A font of the system, or one of the app's resources.
public final class Font {
  private let key: StaticString?
  private let custom: GFont?

  private init(key: StaticString) {
    self.key = key
    custom = nil
  }

  /// Loads a font resource. It is unloaded when nothing uses this any more.
  public init(resource: Int32) {
    key = nil
    custom = fonts_load_custom_font(resource_get_handle(UInt32(bitPattern: resource)))
  }

  deinit {
    if let custom { fonts_unload_custom_font(custom) }
  }

  public var raw: GFont? {
    guard let key else { return custom }
    return fonts_get_system_font(key.cString)
  }

  public static let gothic18Bold = Font(key: "RESOURCE_ID_GOTHIC_18_BOLD")
  public static let gothic24 = Font(key: "RESOURCE_ID_GOTHIC_24")
  public static let gothic09 = Font(key: "RESOURCE_ID_GOTHIC_09")
  public static let gothic14 = Font(key: "RESOURCE_ID_GOTHIC_14")
  public static let gothic14Bold = Font(key: "RESOURCE_ID_GOTHIC_14_BOLD")
  public static let gothic18 = Font(key: "RESOURCE_ID_GOTHIC_18")
  public static let gothic24Bold = Font(key: "RESOURCE_ID_GOTHIC_24_BOLD")
  public static let gothic28 = Font(key: "RESOURCE_ID_GOTHIC_28")
  public static let gothic28Bold = Font(key: "RESOURCE_ID_GOTHIC_28_BOLD")
  public static let bitham30Black = Font(key: "RESOURCE_ID_BITHAM_30_BLACK")
  public static let bitham42Bold = Font(key: "RESOURCE_ID_BITHAM_42_BOLD")
  public static let bitham42Light = Font(key: "RESOURCE_ID_BITHAM_42_LIGHT")
  public static let bitham42MediumNumbers = Font(key: "RESOURCE_ID_BITHAM_42_MEDIUM_NUMBERS")
  public static let bitham34MediumNumbers = Font(key: "RESOURCE_ID_BITHAM_34_MEDIUM_NUMBERS")
  public static let bitham34LightSubset = Font(key: "RESOURCE_ID_BITHAM_34_LIGHT_SUBSET")
  public static let bitham18LightSubset = Font(key: "RESOURCE_ID_BITHAM_18_LIGHT_SUBSET")
  public static let robotoCondensed21 = Font(key: "RESOURCE_ID_ROBOTO_CONDENSED_21")
  public static let robotoBoldSubset49 = Font(key: "RESOURCE_ID_ROBOTO_BOLD_SUBSET_49")
  public static let droidSerif28Bold = Font(key: "RESOURCE_ID_DROID_SERIF_28_BOLD")
  public static let leco20BoldNumbers = Font(key: "RESOURCE_ID_LECO_20_BOLD_NUMBERS")
  public static let leco26BoldNumbersAMPM = Font(key: "RESOURCE_ID_LECO_26_BOLD_NUMBERS_AM_PM")
  public static let leco32BoldNumbers = Font(key: "RESOURCE_ID_LECO_32_BOLD_NUMBERS")
  public static let leco36BoldNumbers = Font(key: "RESOURCE_ID_LECO_36_BOLD_NUMBERS")
  public static let leco38BoldNumbers = Font(key: "RESOURCE_ID_LECO_38_BOLD_NUMBERS")
  public static let leco42Numbers = Font(key: "RESOURCE_ID_LECO_42_NUMBERS")
  public static let leco28LightNumbers = Font(key: "RESOURCE_ID_LECO_28_LIGHT_NUMBERS")

  #if !(PBL_PLATFORM_APLITE || PBL_PLATFORM_BASALT || PBL_PLATFORM_CHALK || PBL_PLATFORM_DIORITE)
  public static let leco60NumbersAMPM = Font(key: "RESOURCE_ID_LECO_60_NUMBERS_AM_PM")
  public static let leco60BoldNumbersAMPM = Font(key: "RESOURCE_ID_LECO_60_BOLD_NUMBERS_AM_PM")
  #endif
}

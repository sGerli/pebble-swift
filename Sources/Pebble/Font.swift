/// A font of the system, or one of the app's resources.
public struct Font {
  /// For the SDK's functions. A resource's font is good as long as a copy of
  /// this `Font` is kept.
  public let raw: GFont?
  /// nil for a font of the system, which needs no memory in the app.
  private let resource: FontResource?

  private init(key: StaticString) {
    raw = fonts_get_system_font(key.cString)
    resource = nil
  }

  /// Loads a font resource. It is unloaded when nothing uses this any more.
  /// Loading takes time and memory: keep the font instead of loading it again.
  public init(resource: Int32) {
    let loaded = FontResource(resource)
    raw = loaded.raw
    self.resource = loaded
  }

  public static var gothic18Bold: Font { Font(key: "RESOURCE_ID_GOTHIC_18_BOLD") }
  public static var gothic24: Font { Font(key: "RESOURCE_ID_GOTHIC_24") }
  public static var gothic09: Font { Font(key: "RESOURCE_ID_GOTHIC_09") }
  public static var gothic14: Font { Font(key: "RESOURCE_ID_GOTHIC_14") }
  public static var gothic14Bold: Font { Font(key: "RESOURCE_ID_GOTHIC_14_BOLD") }
  public static var gothic18: Font { Font(key: "RESOURCE_ID_GOTHIC_18") }
  public static var gothic24Bold: Font { Font(key: "RESOURCE_ID_GOTHIC_24_BOLD") }
  public static var gothic28: Font { Font(key: "RESOURCE_ID_GOTHIC_28") }
  public static var gothic28Bold: Font { Font(key: "RESOURCE_ID_GOTHIC_28_BOLD") }
  public static var bitham30Black: Font { Font(key: "RESOURCE_ID_BITHAM_30_BLACK") }
  public static var bitham42Bold: Font { Font(key: "RESOURCE_ID_BITHAM_42_BOLD") }
  public static var bitham42Light: Font { Font(key: "RESOURCE_ID_BITHAM_42_LIGHT") }
  public static var bitham42MediumNumbers: Font { Font(key: "RESOURCE_ID_BITHAM_42_MEDIUM_NUMBERS") }
  public static var bitham34MediumNumbers: Font { Font(key: "RESOURCE_ID_BITHAM_34_MEDIUM_NUMBERS") }
  public static var bitham34LightSubset: Font { Font(key: "RESOURCE_ID_BITHAM_34_LIGHT_SUBSET") }
  public static var bitham18LightSubset: Font { Font(key: "RESOURCE_ID_BITHAM_18_LIGHT_SUBSET") }
  public static var robotoCondensed21: Font { Font(key: "RESOURCE_ID_ROBOTO_CONDENSED_21") }
  public static var robotoBoldSubset49: Font { Font(key: "RESOURCE_ID_ROBOTO_BOLD_SUBSET_49") }
  public static var droidSerif28Bold: Font { Font(key: "RESOURCE_ID_DROID_SERIF_28_BOLD") }
  public static var leco20BoldNumbers: Font { Font(key: "RESOURCE_ID_LECO_20_BOLD_NUMBERS") }
  public static var leco26BoldNumbersAMPM: Font { Font(key: "RESOURCE_ID_LECO_26_BOLD_NUMBERS_AM_PM") }
  public static var leco32BoldNumbers: Font { Font(key: "RESOURCE_ID_LECO_32_BOLD_NUMBERS") }
  public static var leco36BoldNumbers: Font { Font(key: "RESOURCE_ID_LECO_36_BOLD_NUMBERS") }
  public static var leco38BoldNumbers: Font { Font(key: "RESOURCE_ID_LECO_38_BOLD_NUMBERS") }
  public static var leco42Numbers: Font { Font(key: "RESOURCE_ID_LECO_42_NUMBERS") }
  public static var leco28LightNumbers: Font { Font(key: "RESOURCE_ID_LECO_28_LIGHT_NUMBERS") }

  #if !(PBL_PLATFORM_APLITE || PBL_PLATFORM_BASALT || PBL_PLATFORM_CHALK || PBL_PLATFORM_DIORITE)
  public static var leco60NumbersAMPM: Font { Font(key: "RESOURCE_ID_LECO_60_NUMBERS_AM_PM") }
  public static var leco60BoldNumbersAMPM: Font { Font(key: "RESOURCE_ID_LECO_60_BOLD_NUMBERS_AM_PM") }
  #endif
}

private final class FontResource {
  let raw: GFont?

  init(_ resource: Int32) {
    raw = fonts_load_custom_font(resource_get_handle(UInt32(bitPattern: resource)))
  }

  deinit {
    if let raw { fonts_unload_custom_font(raw) }
  }
}

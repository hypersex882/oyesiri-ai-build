import SwiftUI

/// Únicas claves persistentes de la app. `@AppStorage` vive solo aquí.
/// El estado de la sesión de licencia NO se persiste en P0: es memoria.
struct Preferences {
    @AppStorage("oyesiri.theme") var themeRaw: String = ThemeMode.dark.rawValue
    @AppStorage("oyesiri.language") var languageRaw: String = AppLanguage.spanish.rawValue
    @AppStorage("oyesiri.demoSession") var demoSession: Bool = false
    @AppStorage("oyesiri.selectedAim") var selectedAimRaw: String = AimType.none.rawValue
    @AppStorage("oyesiri.holoArt") var holoArtRaw: String = HoloArt.verde.rawValue
    @AppStorage("oyesiri.holoGame") var holoGameRaw: String = HoloGame.normal.rawValue
    @AppStorage("oyesiri.holoEnabled") var holoEnabled: Bool = false
    /// Ajustes del holograma (payload del Estudio): solo con holo activo.
    @AppStorage("oyesiri.holoSpeed") var holoSpeed: Double = 1.0
    @AppStorage("oyesiri.holoIntensity") var holoIntensity: Double = 1.0
    @AppStorage("oyesiri.autoRestoreOnReturn") var autoRestoreOnReturn: Bool = true
    @AppStorage("oyesiri.selectionDefaultsVersion") var selectionDefaultsVersion: Int = 0
    /// Última región de Free Fire elegida. Solo el código (`sg`/`ind`/`br`):
    /// el UID nunca se persiste aquí, vive en Keychain (`ff.identity.v1`).
    @AppStorage("oyesiri.ffRegion") var ffRegionRaw: String = FFRegion.br.rawValue
    /// Opción geográfica concreta del selector (br/us/na/latam/sg/id/eu/ind).
    @AppStorage("oyesiri.ffRegionChoice") var ffRegionChoiceRaw: String = "br"
    /// 0.5.0+: el servidor detecta la región al vincular el UID.
    @AppStorage("oyesiri.ffRegionAuto") var ffRegionAuto: Bool = true

    static let defaultTheme: ThemeMode = .dark
    static let defaultLanguage: AppLanguage = .spanish
}

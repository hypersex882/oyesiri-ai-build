import SwiftUI

/// Únicas claves persistentes de la app. `@AppStorage` vive solo aquí.
/// El estado de la sesión de licencia NO se persiste en P0: es memoria.
struct Preferences {
    @AppStorage("oyesiri.theme") var themeRaw: String = ThemeMode.dark.rawValue
    @AppStorage("oyesiri.language") var languageRaw: String = AppLanguage.spanish.rawValue
    @AppStorage("oyesiri.demoSession") var demoSession: Bool = false
    @AppStorage("oyesiri.selectedAim") var selectedAimRaw: String = AimType.cabeza.rawValue
    @AppStorage("oyesiri.holoArt") var holoArtRaw: String = HoloArt.verde.rawValue
    @AppStorage("oyesiri.holoGame") var holoGameRaw: String = HoloGame.normal.rawValue
    @AppStorage("oyesiri.holoEnabled") var holoEnabled: Bool = true

    static let defaultTheme: ThemeMode = .dark
    static let defaultLanguage: AppLanguage = .spanish
}

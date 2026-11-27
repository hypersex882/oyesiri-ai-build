import SwiftUI

/// Únicas claves persistentes de la app. `@AppStorage` vive solo aquí.
/// El estado de la sesión de licencia NO se persiste en P0: es memoria.
struct Preferences {
    @AppStorage("oyesiri.theme") var themeRaw: String = ThemeMode.dark.rawValue
    @AppStorage("oyesiri.language") var languageRaw: String = AppLanguage.spanish.rawValue
    @AppStorage("oyesiri.demoSession") var demoSession: Bool = false

    static let defaultTheme: ThemeMode = .dark
    static let defaultLanguage: AppLanguage = .spanish
}

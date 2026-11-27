import Foundation

/// Version y build reales del bundle, en un solo sitio.
/// Evita textos hardcodeados que se quedan viejos al cambiar la version.
enum AppVersion {
    static var short: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1.0"
    }

    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }

    /// Ejemplo: "0.1.0 (1)"
    static var text: String {
        "\(short) (\(build))"
    }

    /// Ejemplo: "0.1.0"
    static var marketing: String { short }
}

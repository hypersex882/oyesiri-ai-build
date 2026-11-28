import Foundation
import UIKit

/// Configuración de red de JARVIS. Todo el tráfico va por HTTPS al Estudio.
enum RemoteConfig {
    static let studioBase = URL(string: "https://estudio.hypersexresellers.com")!
    static let panelBase = URL(string: "https://hypersexresellers.com")!
    /// Worker de licencias del panel (contrato /validate).
    static let licenseBase = URL(string: "https://rx7licen.hypersexapp.workers.dev")!
    static let licenseValidatePath = "/validate"

    static let clientVersion = AppVersion.text
    static let clientUserAgent: String = {
        let version = UIDevice.current.systemVersion
        return "OyeSiri/\(AppVersion.short) (iOS \(version); \(UIDevice.current.model))"
    }()

    static let licenseUserAgent: String = {
        "OyeSiri/\(AppVersion.short) (iOS; \(UIDevice.current.model))"
    }()

    /// Clave pública Ed25519 del servidor: autentica los paquetes aunque haya MITM.
    static let packageSigningPublicKey = "H3An9xd14mWs/zmhEZC1EhLW1nCTos3HeRmwL1McLIg="

    static let requestTimeout: TimeInterval = 20

    // Rutas del servidor del Estudio (server.py).
    static let challengePath = "/api/challenge"
    static let authPath = "/api/auth"
    static let sessionPath = "/api/session"
    static let udidRequestPath = "/api/udid/request"
    static let udidStatusPath = "/api/udid/status"
    static let logoutPath = "/api/logout"
    static let aimOptionsPath = "/api/aim/options"
    static let aimGeneratePath = "/api/generate/3105/aim"
    static let aimProgressPath = "/api/aim/progress"
    static let holoCatalogPath = "/api/holo/catalog"
    static let holoGeneratePath = "/api/holo/generate"
    static let jobsPath = "/api/jobs"
    static let appVersionPath = "/api/app/version"
    static let securityManifestPath = "/api/app/manifest"

    /// Formato de licencia que entrega el panel: Hyp-XXXXXXXXXXXXXXXX.
    static let licenseKeyRegex = "^Hyp-[A-Za-z0-9]{8,32}$"

    /// SPKI SHA-256 (base64) de los certificados de los hosts.
    /// Vacío = confianza TLS del sistema (pinning activable sin tocar código).
    /// Para blindar: rellenar con el hash SPKI de la hoja + un backup.
    static let pinnedSPKI: Set<String> = []

    static func isValidLicenseFormat(_ key: String) -> Bool {
        key.range(of: licenseKeyRegex, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Enmascara la clave para poder mostrarla en la interfaz sin guardarla.
    static func maskLicenseKey(_ key: String) -> String {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > 8 else { return "Hyp-••••••••" }
        let prefix = clean.uppercased().hasPrefix("HYP-") ? "Hyp-" : ""
        let tail = clean.suffix(4)
        return "\(prefix)••••••••\(tail)"
    }
}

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

    /// Formato interno de la licencia (NO mostrar al usuario: sin longitud ni
    /// prefijo en textos/placeholders de la interfaz).
    static let licenseKeyRegex = "^Hyp-[A-Za-z0-9]{8,32}$"

    /// Máscara fija para la clave: NO revela prefijo ni longitud real.
    static let maskedLicensePlaceholder = "••••••••"

    /// SPKI SHA-256 (base64) de los certificados de los hosts.
    /// Vacío = confianza TLS del sistema (pinning activable sin tocar código).
    /// Para blindar: rellenar con el hash SPKI de la hoja + un backup.
    /// Pinning activo contra el intermedio de Google Trust (WE1, válido hasta
    /// 2029) y su raíz GTS Root R4: bloquea CAs falsas, proxies corporativos e
    /// interceptación con certificados instalados, y no se rompe cuando
    /// Cloudflare rota el certificado hoja.
    static let pinnedSPKI: Set<String> = [
        "H7AMYAvicN2+UcFPBz3kJXCDmGrTItZh4ujUBK8hoWg=",
        "YSoUL4CBzo5aJ/ES9gSZTsavsgtHsiLLnTG+BKUdork="
    ]

    /// Únicos hosts a los que la app puede llamar (anti-MITM / anti-cambio de servidor).
    static let allowedHosts: Set<String> = [
        studioBase.host ?? "",
        panelBase.host ?? "",
        licenseBase.host ?? ""
    ]

    static func isAllowedHost(_ host: String?) -> Bool {
        guard let host, !host.isEmpty else { return false }
        return allowedHosts.contains(host.lowercased())
    }

    static func isValidLicenseFormat(_ key: String) -> Bool {
        key.range(of: licenseKeyRegex, options: [.regularExpression, .caseInsensitive]) != nil
    }

    /// Enmascara la clave para mostrarla en la interfaz sin guardarla.
    ///
    /// Formato deliberadamente opaco: ocho puntos fijos (no reflejan la longitud
    /// real) y, si la clave es suficientemente larga, sus últimos 4 caracteres.
    /// Nunca incluye el prefijo de la clave.
    static func maskLicenseKey(_ key: String) -> String {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > 8 else { return maskedLicensePlaceholder }
        return maskedLicensePlaceholder + String(clean.suffix(4))
    }

    /// Normaliza máscaras guardadas por versiones anteriores que filtraban el
    /// prefijo de la clave (p. ej. «Hyp-••••••••C63A» → «••••••••C63A»).
    static func sanitizedLicenseMask(_ mask: String) -> String {
        var clean = mask.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.lowercased().hasPrefix("hyp-") {
            clean = String(clean.dropFirst(4))
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return clean.isEmpty ? maskedLicensePlaceholder : clean
    }
}

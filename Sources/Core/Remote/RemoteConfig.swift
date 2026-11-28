import Foundation
import UIKit

/// Configuración de red de JARVIS. Las cadenas críticas (hosts, rutas,
/// formato de licencia y clave pública) van codificadas para que no aparezcan
/// en claro al hacer `strings` sobre el IPA de la build pública.
enum RemoteConfig {
    static let studioBase = Obfuscated.url("aHR0cHM6Ly9lc3R1ZGlvLmh5cGVyc2V4cmVzZWxsZXJzLmNvbQ==")
    static let panelBase = Obfuscated.url("aHR0cHM6Ly9oeXBlcnNleHJlc2VsbGVycy5jb20=")
    /// Worker de licencias del panel (contrato /validate).
    static let licenseBase = Obfuscated.url("aHR0cHM6Ly9yeDdsaWNlbi5oeXBlcnNleGFwcC53b3JrZXJzLmRldg==")
    static let licenseValidatePath = Obfuscated.string("L3ZhbGlkYXRl")

    static let clientVersion = AppVersion.text
    static let clientUserAgent: String = {
        let version = UIDevice.current.systemVersion
        return "Jarvis/\(AppVersion.short) (iOS \(version); \(UIDevice.current.model))"
    }()

    static let licenseUserAgent: String = {
        "Jarvis/\(AppVersion.short) (iOS; \(UIDevice.current.model))"
    }()

    static let originHeader = Obfuscated.string("aHR0cHM6Ly9lc3R1ZGlvLmh5cGVyc2V4cmVzZWxsZXJzLmNvbQ==")
    static let refererHeader = Obfuscated.string("aHR0cHM6Ly9lc3R1ZGlvLmh5cGVyc2V4cmVzZWxsZXJzLmNvbS8=")

    static let packageSigningPublicKey = Obfuscated.string("SDNBbjl4ZDE0bVdzL3ptaEVaQzFFaExXMW5DVG9zM0hlUm13TDFNY0xJZz0=")

    static let requestTimeout: TimeInterval = 20

    // Rutas del servidor del Estudio.
    static let challengePath = Obfuscated.string("L2FwaS9jaGFsbGVuZ2U=")
    static let authPath = Obfuscated.string("L2FwaS9hdXRo")
    static let sessionPath = Obfuscated.string("L2FwaS9zZXNzaW9u")
    static let udidRequestPath = Obfuscated.string("L2FwaS91ZGlkL3JlcXVlc3Q=")
    static let udidStatusPath = Obfuscated.string("L2FwaS91ZGlkL3N0YXR1cw==")
    static let logoutPath = Obfuscated.string("L2FwaS9sb2dvdXQ=")
    static let aimOptionsPath = Obfuscated.string("L2FwaS9haW0vb3B0aW9ucw==")
    static let aimGeneratePath = Obfuscated.string("L2FwaS9nZW5lcmF0ZS8zMTA1L2FpbQ==")
    static let aimProgressPath = Obfuscated.string("L2FwaS9haW0vcHJvZ3Jlc3M=")
    static let holoCatalogPath = Obfuscated.string("L2FwaS9ob2xvL2NhdGFsb2c=")
    static let holoGeneratePath = Obfuscated.string("L2FwaS9ob2xvL2dlbmVyYXRl")
    static let jobsPath = Obfuscated.string("L2FwaS9qb2Jz")
    static let appVersionPath = Obfuscated.string("L2FwaS9hcHAvdmVyc2lvbg==")
    static let securityManifestPath = Obfuscated.string("L2FwaS9hcHAvbWFuaWZlc3Q=")
    static let securityEventPath = Obfuscated.string("L2FwaS9zZWN1cml0eS9ldmVudA==")

    static let licensePrefix = Obfuscated.string("aHlwLQ==")
    static let licenseKeyRegex = Obfuscated.string("Xkh5cC1bQS1aYS16MC05XXs4LDMyfSQ=")

    static let maskedLicensePlaceholder = "••••••••"

    static let pinnedSPKI: Set<String> = [
        "H7AMYAvicN2+UcFPBz3kJXCDmGrTItZh4ujUBK8hoWg=",
        "YSoUL4CBzo5aJ/ES9gSZTsavsgtHsiLLnTG+BKUdork="
    ]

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

    static func maskLicenseKey(_ key: String) -> String {
        let clean = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard clean.count > 8 else { return maskedLicensePlaceholder }
        return maskedLicensePlaceholder + String(clean.suffix(4))
    }

    static func sanitizedLicenseMask(_ mask: String) -> String {
        var clean = mask.trimmingCharacters(in: .whitespacesAndNewlines)
        if clean.lowercased().hasPrefix(licensePrefix) {
            clean = String(clean.dropFirst(4)).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return clean.isEmpty ? maskedLicensePlaceholder : clean
    }
}

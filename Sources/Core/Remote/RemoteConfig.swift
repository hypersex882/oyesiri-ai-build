import Foundation
import UIKit

/// Configuración de red de JARVIS. Las cadenas críticas (hosts, rutas,
/// formato de licencia y clave pública) van codificadas para que no aparezcan
/// en claro al hacer `strings` sobre el IPA de la build pública.
enum RemoteConfig {
    static let studioBase = Obfuscated.url("enc1:Mgrtq2qllgA2RhWmYDH5xdOgT1IxSDROHrTjGJHweohPiFUCAZfIL3LprukTTsgEGzLVKpy3/+M+O/cjHJhiRc0=")
    static let panelBase = Obfuscated.url("enc1:JmUnK77Qa2xIufw7wnuFbyyf4qv2y3+vBel9xXO3dWGddpipfug12gZM4ahNOGrWRgf/Xfrut6xI")
    /// Comprobación de licencia en el servidor principal (PoW + rate-limit).
    static let licenseCheckPath = Obfuscated.string("enc1:jwL34Hg28HHzlBmxG4QB67vrh6Y+EiPZnS/f2q5DlQmXEL51W5G6lqZ3RRfyCA==")

    static let clientVersion = AppVersion.text
    static let clientUserAgent: String = {
        let version = UIDevice.current.systemVersion
        return "Jarvis/\(AppVersion.short) (iOS \(version); \(UIDevice.current.model))"
    }()

    static let licenseUserAgent: String = {
        "Jarvis/\(AppVersion.short) (iOS; \(UIDevice.current.model))"
    }()

    static let originHeader = Obfuscated.string("enc1:+So40H6pM4HFV364dAy0e6Si2/3S21XK86ONq2lETMzsoSiwlxHDJXSul4PlmgHHhDLjLCCIcxy/3ShYQ+xJGsI=")
    static let refererHeader = Obfuscated.string("enc1:qVzpMqnoQ+51luHHfOwKR/SKqBaV6QgrKqKARnMILax9SC6CAPgd9Zu2grgBdZ6CYwNvQiGFPBh95i83q6XiaBjL")

    static let packageSigningPublicKey = Obfuscated.string("enc1:qABgtc+lKvCdNTzEHIC0uwTZsW5mh9PBFktA0AI9lkIg68uNrMJ4gKVvJhHFcG4VqJDl+FimzVATq8FRZPV5qP45VO0Qr1H6")
    /// Clave pública estática P-256 del servidor para el sobre E2E de la API.
    static let apiEnvelopePublicKey = Obfuscated.string("enc1:L9Bt6p875oQC099KSIDkiPDp4/MHZnkNd0Ox0BjnFvvcbFOpvpMUypBLuFnsjm8huBRMtffZ991SM5MoN0nKbjS6JG4dbgKHoe6G4CSHLOGJ+/5Gy8Q/Rhyw6dHKGzSkp/ozPcFldNVEr94KqsVrqhoND5Y=")

    static let requestTimeout: TimeInterval = 20
    /// Tope total de una descarga (GLB de hasta 20 MB). El timeout por petición
    /// sigue siendo `requestTimeout`; este es el del recurso completo.
    static let resourceTimeout: TimeInterval = 45

    // Rutas del servidor del Estudio.
    static let challengePath = Obfuscated.string("enc1:d6zfueKfdWFSE2cesUtimr7ydYr78kjGrjP435Cto3AufWQFloIdJgRG")
    static let authPath = Obfuscated.string("enc1:IGDsg758h8ydSWQGPublcYmf9EPUUHZh3ZqhIzpgCij3yizopg==")
    static let sessionPath = Obfuscated.string("enc1:oP1K/AIdBFGUDeStUjBAM0CB48RCPKsXTqSF0wQgeiiGwqW+a2DyCg==")
    static let pinBundlePath = Obfuscated.string("enc1:3/pGapcOzhyejN1t/rnYb4+8B5WcAmz+oQ2Zi6xLLQB3ra3/PZiQHF4=")
    /// Límite duro del paquete cifrado y del .3106 descifrado (64 MB).
    static let maxPackageBytes = 64 * 1024 * 1024
    static let maxEncodedPackageBytes = 64 * 1024 * 1024 * 4 / 3 + 16
    static let agreementPath = Obfuscated.string("enc1:VS8rwKUi89t1R8htCoO77BV/Frmc+UXLxjvgCX/Qu5csHfj+YxtKZTsRJoEQYE1cHt4=")
    static let udidRequestPath = Obfuscated.string("enc1:caxWmW3lkKqO6UlUmiX53mv8qOaAnDqIwloat+AM2pPwjwvef+CJlv8WDbCo")
    static let udidStatusPath = Obfuscated.string("enc1:KAnd+bGvQ/dB4gBILPdlSf9yLAp0UoQtL/5ELqoXmym3DrOhA/ySL4ioZmE=")
    static let logoutPath = Obfuscated.string("enc1:P5mZSx44O7eTsQIbtfyQUUZEZXTBhqHtNNSCRfEylccpmwdra5Tm")
    static let aimOptionsPath = Obfuscated.string("enc1:OBK5A+W02SbRju5HTU7AM0atfd/PglAMDpbS3tsiNLD9INapF57eFYekGvw=")
    static let aimGeneratePath = Obfuscated.string("enc1:lpoIh88UUrgd8pKV0IbQwUynnXWKnBFeayMgwh2L0f/P0OQZgi4wdqg40IrXcvfCnuQ=")
    static let aimProgressPath = Obfuscated.string("enc1:mFzKoa0ki0fvWbpkCJkUZYK8BIxStIz0ZGsTm0Y0NoVtXDe3uPyI0DReUfUm")
    static let holoCatalogPath = Obfuscated.string("enc1:IVeF61MqcIZs+g0uJtqgQls2qUiGkU1gnE6gnA0IplBm9tU7lAPpIBTdFoXq")
    static let holoGeneratePath = Obfuscated.string("enc1:KYXGV/z3g8tMie7XB+BV7tD0vs+8EYfGr7tLN4PrJWPfxeOj1PCx056zN7zDKg==")
    static let jobsPath = Obfuscated.string("enc1:7UfeJC/ojFb9xMPn56zbZMe3noQvCNKvVQ+7gsEDKWT9BjZc7g==")
    static let appVersionPath = Obfuscated.string("enc1:Q1jr4rhMR/PrVDDFVIysnFBSEUcyIiZM9vdC1RouiIM7OFynvCxy9iczp8U=")
    static let securityManifestPath = Obfuscated.string("enc1:ace6DpfkK9t1aRsJO1SzZSuUv6b0/U/DfY3GD1a8LXbgggf54rRPt2KWCADW")
    static let securityEventPath = Obfuscated.string("enc1:g4gUDd9UN4ShOBaRq2b8D1uut7efn0+l+o3/m1AtqHk4DX8lycLyv3xnp47P/F4=")

    // Rutas de Free Fire: vínculo del UID (paso 3 del login) y outfit del
    // preview AIM. Igual que el resto, en base64 para no aparecer en `strings`.
    static let ffLinkPath = Obfuscated.string("enc1:reNuDvGmg5ZICeFu7BFTq+OqEU9yXwQI6PIBo1nIKVLZpdFHwhqo4g==")
    static let ffOutfitPath = Obfuscated.string("enc1:5brc7b4gV50wYbRP3I0h7GYs4OLsZxi/9FTp0eWvSkKS5gwinn/ok/eO")
    static let ffImagePath = Obfuscated.string("enc1:aEDV0paTZ5jMQynrrx/ypHd2FKJBrVaKx+UKBOUALajs42E5/9TLb+c=")
    static let ffGLBPath = Obfuscated.string("enc1:7saCVoydpsgryuUHcqosjlZdyuAEaMKBz1HS9wEA2haV9E5QSYJ3SESRuWaEDA==")
    static let ffOutfitImagePath = Obfuscated.string("enc1:lyZlJqa46unedJCFI314MU2ZFy8wwB753yuWvHKI/+8M5Sfq1EEMSuyfMGmbjg==")

    static let licensePrefix = Obfuscated.string("enc1:Ruz8ckSwLDkKDOH1rpSqisCHqGaWU0JCg9a6bU20d1M=")
    static let licenseKeyRegex = Obfuscated.string("enc1:B5wuaMUwp8sOe7iOuGViA7rMFNfZnLHRD34rbpRrLz3ZXhgyYX5YMt5pylmMt5skKWdPatRV2icw")

    static let maskedLicensePlaceholder = "••••••••"

    static let pinnedSPKI: Set<String> = [
        "H7AMYAvicN2+UcFPBz3kJXCDmGrTItZh4ujUBK8hoWg=",
        "YSoUL4CBzo5aJ/ES9gSZTsavsgtHsiLLnTG+BKUdork="
    ]

    static let allowedHosts: Set<String> = [
        studioBase.host ?? "",
        panelBase.host ?? ""
    ]

    static func isAllowedHost(_ host: String?) -> Bool {
        guard let host, !host.isEmpty else { return false }
        return allowedHosts.contains(host.lowercased())
    }

    /// Hosts adicionales autorizados para la CDN del outfit (`glb_url` e
    /// `image_url` firmadas). Vacío = solo los hosts del Estudio. Se poblará
    /// cuando el servidor entregue el CDN definitivo; mientras tanto, una URL
    /// de otro host se rechaza (evita que un servidor comprometido apunte a
    /// cualquier sitio).
    static let outfitCDNHosts: Set<String> = []

    static func isAllowedOutfitHost(_ host: String?) -> Bool {
        guard let host, !host.isEmpty else { return false }
        let normalized = host.lowercased()
        if allowedHosts.contains(normalized) { return true }
        return outfitCDNHosts.contains(normalized)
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
        // Quita el prefijo de la familia (Jrv- nuevo; Hyp- de claves antiguas).
        let lowered = clean.lowercased()
        for prefix in [licensePrefix, "hyp-"] where lowered.hasPrefix(prefix) {
            clean = String(clean.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }
        return clean.isEmpty ? maskedLicensePlaceholder : clean
    }
}

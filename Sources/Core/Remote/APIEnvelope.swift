import CryptoKit
import Foundation

/// Sobre E2E de la API: cifra el cuerpo de las peticiones y las respuestas
/// JSON con la clave estática P-256 del servidor y la clave de acuerdo del
/// dispositivo. TLS + pinning siguen siendo la primera capa; esto impide que
/// un proxy vea o parsee el JSON aunque rompa TLS, y no depende de cabeceras
/// que Cloudflare pueda reescribir.
enum APIEnvelope {
    static let requestInfo = "JARVIS-API-REQUEST"
    static let responseInfo = "JARVIS-API-RESPONSE"

    static let clientPublicKey: String = DeviceAgreement.shared.publicKeyBase64

    static let requestKey: SymmetricKey? = DeviceAgreement.shared.apiEnvelopeKey(
        serverPublicKeyBase64: RemoteConfig.apiEnvelopePublicKey,
        info: requestInfo
    )

    static let responseKey: SymmetricKey? = DeviceAgreement.shared.apiEnvelopeKey(
        serverPublicKeyBase64: RemoteConfig.apiEnvelopePublicKey,
        info: responseInfo
    )

    static func shouldEnvelope(url: URL, method: String) -> Bool {
        guard url.path.hasPrefix("/api/") else { return false }
        guard !url.path.contains("/glb"), !url.path.hasSuffix("/image") else { return false }
        return true
    }

    static func encrypt(_ data: Data, key: SymmetricKey) -> Data? {
        guard let sealed = try? AES.GCM.seal(data, using: key) else { return nil }
        return sealed.combined
    }

    static func decrypt(_ data: Data, key: SymmetricKey) -> Data? {
        guard let box = try? AES.GCM.SealedBox(combined: data) else { return nil }
        return try? AES.GCM.open(box, using: key)
    }
}

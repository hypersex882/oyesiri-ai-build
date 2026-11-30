import CryptoKit
import Foundation

enum SecurityManifestError: LocalizedError {
    case badResponse
    case invalidSignature
    case assetsMismatch

    var errorDescription: String? {
        switch self {
        case .badResponse:
            return "El servidor devolvió un manifest de seguridad inválido."
        case .invalidSignature:
            return "El manifest de seguridad no tiene una firma válida."
        case .assetsMismatch:
            return "Los assets visuales no coinciden con el manifest firmado del servidor."
        }
    }
}

/// Manifest firmado por el servidor. La app verifica Ed25519 y después el hash
/// de `Assets.car`; si no coincide, bloquea licencia/activación.
///
/// Además expone el `text_sha256` FIRMADO que use `SecurityGuard` para el check
/// de integridad de las secciones Mach-O `__text`: al comparar contra un valor
/// firmado por el servidor, parchear el binario y reescribir el Info.plist local
/// ya no sirve (el atacante tendría que falsificar la firma Ed25519).
enum SecurityManifestService {
    private static let textHashLock = NSLock()
    private static var cachedSignedTextSHA256: (build: Int, hash: String)?

    /// Hash de `__text` firmado por el servidor para la build instalada, o nil
    /// si no hay manifest firmado disponible o no trae `text_sha256`.
    ///
    /// Solo se publica después de validar la firma Ed25519 del manifest y solo
    /// si el manifest corresponde a la build en ejecución; en cualquier otro
    /// caso el llamador debe caer al hash local del Info.plist.
    static func signedTextSHA256() -> String? {
        textHashLock.lock()
        defer { textHashLock.unlock() }
        guard let cached = cachedSignedTextSHA256 else { return nil }
        guard cached.build == (Int(AppVersion.build) ?? 0) else { return nil }
        return cached.hash
    }

    /// Guarda (o limpia) el hash firmado. Se llama solo tras verificar la firma.
    private static func storeSignedTextSHA256(build: Int, raw: Any?) {
        textHashLock.lock()
        defer { textHashLock.unlock() }
        guard let raw = raw as? String else {
            cachedSignedTextSHA256 = nil
            return
        }
        let clean = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard clean.count == 64, clean.allSatisfy({ $0.isHexDigit }) else {
            cachedSignedTextSHA256 = nil
            return
        }
        cachedSignedTextSHA256 = (build, clean)
    }

    static func verifyInstalledAssets() async throws {
        let response = try await APIClient.shared.get(path: RemoteConfig.securityManifestPath)
        guard response.status == 200,
              let root = response.jsonDictionary(),
              root["ok"] as? Bool == true,
              let manifestB64 = root["manifest_b64"] as? String,
              let signatureB64 = root["signature"] as? String,
              let raw = Data(base64Encoded: manifestB64),
              let signature = Data(base64Encoded: signatureB64),
              let publicKeyData = Data(base64Encoded: RemoteConfig.packageSigningPublicKey),
              let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKeyData),
              publicKey.isValidSignature(signature, for: raw) else {
            throw SecurityManifestError.invalidSignature
        }
        guard let jsonObject = try? JSONSerialization.jsonObject(with: raw),
              let object = jsonObject as? [String: Any],
              let build = object["build"] as? Int else {
            throw SecurityManifestError.badResponse
        }
        // El hash de __text solo es útil si el manifest describe ESTA build; si
        // el servidor ya publicó una posterior, el update gate manda y se
        // ignora (además se limpia cualquier valor cacheado de otra build).
        let currentBuild = Int(AppVersion.build) ?? 0
        guard build == currentBuild else {
            storeSignedTextSHA256(build: build, raw: nil)
            return
        }
        // Campo nuevo y opcional: hash firmado de __text (compatible con
        // servidores que aún no lo envían). Se cachea antes del check de assets
        // para que sea independiente de ese otro campo.
#if KERNEL_BUILD
        // La variante kernel privada tiene otro __TEXT que la build pública y
        // el servidor publica el hash de la build pública. Para no bloquearla
        // por un falso tamper, esta variante usa el hash local inyectado por CI
        // (sigue cubierto el check de assets y la firma/build del manifest).
        storeSignedTextSHA256(build: build, raw: nil)
#else
        storeSignedTextSHA256(build: build, raw: object["text_sha256"])
#endif
        guard let expected = object["assets_sha256"] as? String,
              expected.count == 64 else {
            throw SecurityManifestError.badResponse
        }
        let assetsURL = Bundle.main.bundleURL.appendingPathComponent("Assets.car")
        guard let assets = try? Data(contentsOf: assetsURL) else {
            throw SecurityManifestError.badResponse
        }
        let actual = SHA256.hash(data: assets).map { String(format: "%02x", $0) }.joined()
        guard actual == expected.lowercased() else {
            throw SecurityManifestError.assetsMismatch
        }
    }
}

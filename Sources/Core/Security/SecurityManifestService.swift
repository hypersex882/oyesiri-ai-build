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
enum SecurityManifestService {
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
              let build = object["build"] as? Int,
              let expected = object["assets_sha256"] as? String,
              expected.count == 64 else {
            throw SecurityManifestError.badResponse
        }
        // Si el servidor ya publicó una build posterior, el update gate manda.
        guard build == (Int(AppVersion.build) ?? 0) else { return }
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

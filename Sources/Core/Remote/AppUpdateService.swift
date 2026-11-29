import CryptoKit
import Foundation

/// Respuesta de /api/app/version. No contiene secretos: solo política de
/// actualización y enlace de descarga.
struct AppUpdateInfo: Equatable, Identifiable {
    let latestVersion: String
    let latestBuild: Int
    let minimumVersion: String
    let minimumBuild: Int
    let force: Bool
    let downloadURL: String
    let notes: String

    var id: Int { latestBuild }
    var hasDownload: Bool { !downloadURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var latestLabel: String { "\(latestVersion) (\(latestBuild))" }
    var minimumLabel: String { "\(minimumVersion) (\(minimumBuild))" }
}

enum AppUpdateService {
    static func fetch() async throws -> AppUpdateInfo {
        let response = try await APIClient.shared.get(path: RemoteConfig.appVersionPath)
        guard response.status == 200,
              let root = response.jsonDictionary() else {
            throw RemoteError(code: .badResponse, message: "Respuesta de actualización inválida.")
        }

        // El gate de actualización SIEMPRE debe venir firmado con Ed25519.
        // Antes, si faltaban los campos de firma, se aceptaba el payload sin
        // verificar: un MITM podía quitarlos y alterar minimum_build/download_url.
        guard let rawB64 = root["version_b64"] as? String,
              let signatureB64 = root["version_signature"] as? String,
              !rawB64.isEmpty, !signatureB64.isEmpty,
              let raw = Data(base64Encoded: rawB64),
              let signature = Data(base64Encoded: signatureB64) else {
            throw RemoteError(code: .badResponse,
                             message: "La actualización no viene firmada por el servidor.")
        }
        guard let keyData = Data(base64Encoded: RemoteConfig.packageSigningPublicKey),
              let key = try? Curve25519.Signing.PublicKey(rawRepresentation: keyData),
              key.isValidSignature(signature, for: raw) else {
            throw RemoteError(code: .badResponse,
                             message: "La actualización no está firmada por el servidor oficial.")
        }

        // Parsear el payload FIRMADO, no el campo update sin firmar: si se
        // usara root["update"], un MITM podría cambiar minimum_build o
        // download_url manteniendo version_b64/signature válidos.
        guard let signedObject = try? JSONSerialization.jsonObject(with: raw),
              let payload = signedObject as? [String: Any] else {
            throw RemoteError(code: .badResponse,
                             message: "El payload firmado de actualización no es válido.")
        }

        func int(_ key: String, _ fallback: Int) -> Int {
            if let n = payload[key] as? NSNumber { return n.intValue }
            if let s = payload[key] as? String, let n = Int(s) { return n }
            return fallback
        }
        func text(_ key: String, _ fallback: String) -> String {
            (payload[key] as? String) ?? fallback
        }
        let latestBuild = int("latest_build", 1)
        let minimumBuild = int("minimum_build", latestBuild)
        let rawDownloadURL = text("download_url", "")
        return AppUpdateInfo(
            latestVersion: text("latest_version", "0.0.0"),
            latestBuild: latestBuild,
            minimumVersion: text("minimum_version", text("latest_version", "0.0.0")),
            minimumBuild: minimumBuild,
            force: (payload["force"] as? Bool) ?? false,
            downloadURL: sanitizedDownloadURL(rawDownloadURL),
            notes: text("notes", "")
        )
    }

    /// Solo se acepta una URL HTTPS en un host oficial; cualquier otro enlace
    /// de descarga se descarta (un atacante no puede redirigir la actualización).
    private static func sanitizedDownloadURL(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              url.scheme?.lowercased() == "https",
              RemoteConfig.isAllowedHost(url.host) else {
            return ""
        }
        return url.absoluteString
    }
}

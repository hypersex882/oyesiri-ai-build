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
              let root = response.jsonDictionary(),
              let payload = root["update"] as? [String: Any] else {
            throw RemoteError(code: .badResponse, message: "Respuesta de actualización inválida.")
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
        return AppUpdateInfo(
            latestVersion: text("latest_version", "0.0.0"),
            latestBuild: latestBuild,
            minimumVersion: text("minimum_version", text("latest_version", "0.0.0")),
            minimumBuild: minimumBuild,
            force: (payload["force"] as? Bool) ?? false,
            downloadURL: text("download_url", ""),
            notes: text("notes", "")
        )
    }
}

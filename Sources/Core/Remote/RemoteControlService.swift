import CryptoKit
import Foundation

/// Resultado de una acción ejecutada en el servidor (no se guarda ningún parche).
struct RemoteApplyOutcome: Equatable {
    let title: String
    let detail: String
    let sha256: String?
}

/// Paquete .3106 generado por el servidor, SOLO en memoria.
struct RemotePreparedPackage {
    let label: String
    let data: Data
    let sha256: String
}

/// Catálogo AIM remoto (mínimo necesario para el cliente).
struct RemoteAimOption: Decodable {
    let token: String
    let label: String?
}

struct RemoteGameOption: Decodable {
    let token: String
    let label: String?
}

private struct AimOptionsResponse: Decodable {
    let ok: Bool
    let games: [RemoteGameOption]?
    let aims: [RemoteAimOption]?
    let message: String?
}

/// Genera AIM/Holo en el servidor del Estudio. La app NUNCA guarda el paquete
/// en disco: se solicita al servidor, se mantiene en memoria y se aplica con
/// el motor local; al desactivar se restaura el original.
final class RemoteControlService {
    static let shared = RemoteControlService()

    private let client = APIClient.shared
    private var cachedAimOptions: AimOptionsResponse?
    private let downloadSession: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        config.urlCache = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        return URLSession(configuration: config)
    }()

    // MARK: - AIM

    func aimOptions(session: RemoteSession) async throws -> [RemoteAimOption] {
        if let cached = cachedAimOptions?.aims { return cached }
        let response = try await client.get(
            path: RemoteConfig.aimOptionsPath,
            cookies: AuthService.shared.cookies(for: session)
        )
        let decoded = try JSONDecoder().decode(AimOptionsResponse.self, from: response.data)
        guard decoded.ok else {
            throw RemoteError(
                code: .server,
                message: decoded.message ?? "El catálogo AIM no está disponible."
            )
        }
        cachedAimOptions = decoded
        return decoded.aims ?? []
    }

    func aimGameToken(session: RemoteSession) async -> String {
        if cachedAimOptions == nil {
            _ = try? await aimOptions(session: session)
        }
        if let games = cachedAimOptions?.games {
            if let preferred = games.first(where: { $0.token.lowercased().contains("th") }) {
                return preferred.token
            }
            if let first = games.first { return first.token }
        }
        return "ffth2026"
    }

    /// Genera el paquete AIM y lo devuelve en memoria (sin escribir en disco).
    func prepareAim(aim: String, game requestedGame: String? = nil, session: RemoteSession) async throws -> RemotePreparedPackage {
        let game: String
        if let requestedGame {
            game = requestedGame
        } else {
            game = await aimGameToken(session: session)
        }
        let response = try await client.post(
            path: RemoteConfig.aimGeneratePath,
            payload: [
                "game": game,
                "aim": aim,
                "antenna": "sin",
                "name": "OYE SIRI",
                "label": ""
            ],
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "El servidor no pudo preparar el AIM."
            )
        }
        let label = (json["aim_label"] as? String) ?? aim.uppercased()
        let data = try await packageData(
            from: json,
            session: session,
            label: "AIM"
        )
        return RemotePreparedPackage(
            label: label,
            data: data,
            sha256: (json["sha256"] as? String) ?? Self.sha256(data)
        )
    }

    // MARK: - HOLO ARMA

    func holoGameToken(for game: HoloGame) -> String {
        switch game {
        case .normal: return "ffth2026"
        case .max: return "ffmax2026"
        }
    }

    /// El generador AIM usa tokens distintos a Holo: ffth / ffmax.
    func aimGameToken(for game: HoloGame) -> String {
        switch game {
        case .normal: return "ffth"
        case .max: return "ffmax"
        }
    }

    /// Genera el paquete Holo Arma y lo descarga SOLO en memoria.
    func prepareHolo(art: HoloArt, game: HoloGame, session: RemoteSession) async throws -> RemotePreparedPackage {
        let payload: [String: Any] = [
            "game": holoGameToken(for: game),
            "art": art.remoteToken,
            "effect": "none",
            "color": "",
            "speed": 1.0,
            "intensity": 1.0,
            "name": "OYE SIRI"
        ]
        let response = try await client.post(
            path: RemoteConfig.holoGeneratePath,
            payload: payload,
            cookies: AuthService.shared.cookies(for: session),
            csrf: session.csrf
        )
        let json = response.jsonDictionary() ?? [:]
        guard json["ok"] as? Bool == true else {
            throw RemoteError(
                code: .server,
                message: (json["message"] as? String) ?? "El servidor no pudo preparar el holograma."
            )
        }
        let label = (json["art_label"] as? String) ?? art.title
        let data = try await packageData(
            from: json,
            session: session,
            label: "HOLO"
        )
        return RemotePreparedPackage(
            label: label,
            data: data,
            sha256: (json["sha256"] as? String) ?? Self.sha256(data)
        )
    }

    // MARK: - Paquete

    private func packageData(
        from json: [String: Any],
        session: RemoteSession,
        label: String
    ) async throws -> Data {
        if let base64 = json["data_b64"] as? String,
           let data = Data(base64Encoded: base64), !data.isEmpty {
            return data
        }
        if let urlString = json["download_url"] as? String,
           let url = URL(string: urlString), url.scheme?.lowercased() == "https" {
            return try await download(url: url, session: session, label: label)
        }
        throw RemoteError(
            code: .server,
            message: "El servidor no devolvió el paquete de \(label)."
        )
    }

    private func download(url: URL, session: RemoteSession, label: String) async throws -> Data {
        func perform(with cookies: [String: String]) async throws -> Data {
            var request = URLRequest(url: url)
            request.httpMethod = "GET"
            request.setValue(RemoteConfig.clientUserAgent, forHTTPHeaderField: "User-Agent")
            if !cookies.isEmpty {
                let header = cookies.map { "\($0.key)=\($0.value)" }.joined(separator: "; ")
                request.setValue(header, forHTTPHeaderField: "Cookie")
            }
            let (data, response) = try await downloadSession.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw RemoteError(code: .network, message: "No se pudo descargar el paquete \(label).")
            }
            guard (200...299).contains(http.statusCode) else {
                throw RemoteError(
                    code: .server,
                    message: "El servidor rechazó la descarga del paquete \(label) (\(http.statusCode))."
                )
            }
            guard data.count > 32, data.count < 80 * 1024 * 1024 else {
                throw RemoteError(code: .server, message: "Paquete \(label) inválido o demasiado grande.")
            }
            return data
        }

        do {
            return try await perform(with: AuthService.shared.cookies(for: session))
        } catch {
            // El enlace firmado puede no necesitar cookies; reintento limpio.
            return try await perform(with: [:])
        }
    }

    static func sha256(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

extension HoloArt {
    /// Token que entiende el generador del servidor.
    var remoteToken: String {
        switch self {
        case .verde: return "VERDE"
        case .fuego: return "FUEGO"
        case .calavera: return "CALAVERA"
        case .sangre: return "SANGRE"
        case .halowen: return "HALOWEN"
        }
    }
}

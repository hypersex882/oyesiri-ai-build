import Foundation

/// Resultado de una acción ejecutada en el servidor (no se guarda ningún parche).
struct RemoteApplyOutcome: Equatable {
    let title: String
    let detail: String
    let sha256: String?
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

/// Genera AIM/Holo en el servidor del Estudio. La app NUNCA guarda el paquete:
/// se solicita al servidor para cada acción y solo se conserva el resultado
/// (estado, hash y etiquetas) en memoria.
final class RemoteControlService {
    static let shared = RemoteControlService()

    private let client = APIClient.shared
    private var cachedAimOptions: AimOptionsResponse?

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

    func applyAim(aim: String, session: RemoteSession) async throws -> RemoteApplyOutcome {
        let game = await aimGameToken(session: session)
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
        let gameLabel = (json["game_label"] as? String) ?? game.uppercased()
        let sha = json["sha256"] as? String
        return RemoteApplyOutcome(
            title: label,
            detail: "Procesado para \(gameLabel) · sin guardar archivos en el dispositivo",
            sha256: sha
        )
    }

    // MARK: - HOLO ARMA

    func holoGameToken(for game: HoloGame) -> String {
        switch game {
        case .normal: return "ffth2026"
        case .max: return "ffmax2026"
        }
    }

    func applyHolo(art: HoloArt, game: HoloGame, session: RemoteSession) async throws -> RemoteApplyOutcome {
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
        let artLabel = (json["art_label"] as? String) ?? art.title
        let gameLabel = (json["game_label"] as? String) ?? game.title
        let sha = json["sha256"] as? String
        return RemoteApplyOutcome(
            title: artLabel,
            detail: "Holo procesado para \(gameLabel) · sin guardar archivos en el dispositivo",
            sha256: sha
        )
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

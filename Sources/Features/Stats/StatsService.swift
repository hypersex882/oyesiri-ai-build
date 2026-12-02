import Foundation

/// Servicio del panel de estadísticas: consulta el perfil completo del jugador
/// (`POST /api/ff/profile`) con la misma autenticación que el outfit.
actor StatsService {
    static let shared = StatsService()

    private let client = APIClient.shared

    func fetchProfile(
        uid rawUID: String,
        region: FFRegion,
        session: RemoteSession
    ) async throws -> FFProfile {
        let uid = FFUID.normalize(rawUID)
        guard FFUID.isValid(uid) else { throw FFError.invalidUID }
        let payload: [String: Any] = [
            "uid": uid,
            "region": region.serverCode,
            "refresh": true,
        ]
        do {
            let response = try await client.post(
                path: "/api/ff/profile",
                payload: payload,
                cookies: AuthService.shared.cookies(for: session),
                csrf: session.csrf,
                timeout: 15
            )
            let decoder = JSONDecoder()
            decoder.keyDecodingStrategy = .convertFromSnakeCase
            guard let profile = try? decoder.decode(FFProfile.self, from: response.data) else {
                throw FFError.server
            }
            return profile
        } catch is CancellationError {
            throw FFError.cancelled
        } catch let error as FFError {
            throw error
        } catch let remote as RemoteError {
            throw FFError.from(remote: remote)
        } catch {
            throw FFError.server
        }
    }

    /// Estadísticas de carrera (endpoint opcional según el plan de la API).
    /// Devuelve `nil` si el proveedor no las incluye: la UI muestra el aviso.
    func fetchCareerStats(
        uid rawUID: String,
        region: FFRegion,
        session: RemoteSession
    ) async -> [String: Any]? {
        let uid = FFUID.normalize(rawUID)
        guard FFUID.isValid(uid) else { return nil }
        let payload: [String: Any] = ["uid": uid, "region": region.serverCode]
        do {
            let response = try await client.post(
                path: "/api/ff/stats",
                payload: payload,
                cookies: AuthService.shared.cookies(for: session),
                csrf: session.csrf,
                timeout: 15
            )
            let doc = try JSONSerialization.jsonObject(with: response.data) as? [String: Any]
            return doc?["stats"] as? [String: Any]
        } catch {
            return nil
        }
    }
}

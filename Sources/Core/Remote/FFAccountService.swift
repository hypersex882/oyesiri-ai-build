import Foundation

/// Vínculo del UID de Free Fire con la sesión del Estudio (`POST /api/ff/link`).
///
/// Reutiliza la sesión ya abierta: cookie `__Host-ipa_session`/`__Host-ipa_device`
/// + `x-csrf` + firma `X-Jarvis-Signature` que añade `APIClient`. No toca
/// `AuthService.login` ni el payload de `/api/auth`, y **nunca** modifica
/// `LicenseStep` ni registra `LicenseLockout`: un fallo aquí no puede bloquear
/// el acceso más allá de lo que decida la vista.
final class FFAccountService {
    static let shared = FFAccountService()

    private let client = APIClient.shared

    private init() {}

    /// ``regionCode`` puede ser `br`/`sg`/`ind` o `auto`: con `auto` el
    /// servidor prueba los tres grupos y devuelve el que contiene la cuenta.
    func link(uid rawUID: String, regionCode: String, session: RemoteSession) async throws -> FFAccountLink {
        let uid = FFUID.normalize(rawUID)
        guard FFUID.isValid(uid) else { throw FFError.invalidUID }
        let requested = regionCode.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let isAuto = requested.isEmpty || requested == "auto"

        let payload: [String: Any] = [
            "uid": uid,
            "region": isAuto ? "auto" : requested
        ]

        var lastError: FFError = .server
        // Un reintento corto: el vínculo ocurre en el login y no debe eternizarse.
        for attempt in 0..<2 {
            if attempt > 0 {
                try await Task.sleep(nanoseconds: 500_000_000)
            }
            do {
                let response = try await client.post(
                    path: RemoteConfig.ffLinkPath,
                    payload: payload,
                    cookies: AuthService.shared.cookies(for: session),
                    csrf: session.csrf,
                    // A-FF1: el vínculo ocurre dentro del login; no puede
                    // quedarse 20 s sin feedback.
                    timeout: OutfitLimits.linkTimeout
                )
                try Task.checkCancellation()
                let link = try decode(response.data)
                guard link.ok else {
                    throw FFError.server
                }
                // Coherencia: mismo UID; si la región era manual, el servidor
                // debe devolver ese mismo grupo (en automático manda el servidor).
                guard FFUID.normalize(link.uid) == uid else {
                    throw FFError.server
                }
                if !isAuto, FFRegion.from(link.region) != FFRegion.from(requested) {
                    throw FFError.server
                }
                return link
            } catch is CancellationError {
                throw FFError.cancelled
            } catch let error as FFError {
                throw error
            } catch let remote as RemoteError {
                let mapped = FFError.from(remote: remote)
                lastError = mapped
                // Solo la red se reintenta. Un timeout se devuelve tal cual:
                // 12 s + 12 s de reintento dejarían el login 24 s sin salida;
                // `AppState` ofrece "Entrar sin outfit" con `.timedOut`.
                guard mapped == .network else { throw mapped }
            } catch {
                throw FFError.server
            }
        }
        throw lastError
    }

    // MARK: - Decodificación

    private func decode(_ data: Data) throws -> FFAccountLink {
        do {
            return try JSONDecoder().decode(FFAccountLink.self, from: data)
        } catch {
            throw FFError.server
        }
    }
}

import Foundation
import UIKit

/// Validación de licencias contra el worker de licencias del panel
/// (`/validate`). Contrato del sistema rx7licen:
///   POST { key: "Jrv-XXXXXXXXXXXXXXXX", udid: "<hex del dispositivo>" }
///   200 → { success, key, remaining, expires_at, activated_at, plan, days, duration_days }
///   403 → revoked/expired/other_device/paused/share_detected/banned/maintenance/udid_required/udid_invalid/ipa_mismatch
///   404 → not_found
///   429 → rate_limited
final class LicenseValidator {
    static let shared = LicenseValidator()

    struct Result {
        let plan: String
        let expiresAt: TimeInterval
        let activatedAt: TimeInterval
        let durationDays: Int
        let remainingSeconds: Int
    }

    enum Failure: LocalizedError {
        case invalidKey
        case expired
        case revoked
        case otherDevice
        case paused
        case banned
        case maintenance
        case udidRequired
        case udidInvalid
        case ipaMismatch
        case rateLimited(Int)
        case notFound
        case server(String)
        case network

        var errorDescription: String? {
            switch self {
            case .invalidKey, .notFound:
                return "Clave incorrecta. Revísala en el panel."
            case .expired:
                return "La licencia ha caducado. Renueva tu clave en el panel."
            case .revoked:
                return "La licencia fue revocada desde el panel."
            case .otherDevice:
                return "Esta licencia ya está vinculada a otro dispositivo. Desvincúlala desde el panel y vuelve a intentarlo."
            case .paused:
                return "La licencia está pausada. Contacta con el soporte."
            case .banned:
                return "Este dispositivo está bloqueado por el sistema de licencias."
            case .maintenance:
                return "El sistema de licencias está en mantenimiento. Inténtalo más tarde."
            case .udidRequired:
                return "El servidor exige el identificador del dispositivo. Vuelve a intentarlo."
            case .udidInvalid:
                return "El identificador del dispositivo no es válido para la licencia."
            case .ipaMismatch:
                return "La licencia pertenece a otra compilación. Usa la clave correcta."
            case .rateLimited(_):
                return "Demasiados intentos. Espera unos minutos y vuelve a probar."
            case .server(_):
                // Los mensajes del servidor no se muestran crudos: podrían
                // revelar detalles del formato o de la clave.
                return "No se pudo validar la clave. Inténtalo de nuevo."
            case .network:
                return "No se pudo conectar con el servidor de licencias. Revisa tu conexión."
            }
        }
    }

    func validate(key rawKey: String) async throws -> Result {
        let key = rawKey.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        guard RemoteConfig.isValidLicenseFormat(key) else {
            throw Failure.invalidKey
        }
        do {
            // Challenge + PoW + comprobación EN EL SERVIDOR PRINCIPAL.
            // Antes se enviaba la clave y el UDID a un worker externo sin
            // pinning; eso permitía interceptación/fuga de credenciales.
            let challengeResponse = try await APIClient.shared.get(path: RemoteConfig.challengePath)
            let challengeJSON = challengeResponse.jsonDictionary() ?? [:]
            guard let challenge = challengeJSON["challenge"] as? String,
                  let difficulty = challengeJSON["difficulty"] as? Int else {
                throw Failure.server("challenge")
            }
            let nonce = try await Task.detached(priority: .userInitiated) {
                try AuthService.solveProofOfWork(challenge: challenge, difficulty: difficulty)
            }.value
            let payload: [String: Any] = [
                "code": key,
                "challenge": challenge,
                "nonce": nonce,
                "device": KeychainStore.deviceUUID,
            ]
            let response = try await APIClient.shared.post(
                path: RemoteConfig.licenseCheckPath,
                payload: payload
            )
            let json = response.jsonDictionary() ?? [:]
            guard json["ok"] as? Bool == true else {
                throw Failure.server("bad_response")
            }
            if json["valid"] as? Bool != true {
                let reason = (json["reason"] as? String)?.lowercased() ?? "invalid"
                switch reason {
                case "expired":
                    throw Failure.expired
                case "disabled":
                    throw Failure.maintenance
                case "unavailable":
                    throw Failure.network
                default:
                    throw Failure.invalidKey
                }
            }
            let expiresAt = timeInterval(from: json["expires_at"])
            return Result(
                plan: (json["plan"] as? String) ?? "default",
                expiresAt: expiresAt,
                activatedAt: 0,
                durationDays: 0,
                remainingSeconds: 0
            )
        } catch let failure as Failure {
            throw failure
        } catch let remote as RemoteError {
            switch remote.code {
            case .rateLimited(let retry):
                throw Failure.rateLimited(retry)
            case .invalidKey:
                throw Failure.invalidKey
            case .expiredKey:
                throw Failure.expired
            case .maintenance:
                throw Failure.maintenance
            case .network:
                throw Failure.network
            default:
                throw Failure.server(remote.message)
            }
        } catch {
            throw Failure.network
        }
    }

    /// Segundos que pide esperar el servidor en un `rate_limited` (0 = sin dato).
    private func retrySeconds(from json: [String: Any]) -> Int {
        if let value = json["retry"] as? Int { return max(0, value) }
        if let value = json["retry"] as? Double { return max(0, Int(value)) }
        if let value = json["retry_after"] as? Int { return max(0, value) }
        if let value = json["retry_after"] as? Double { return max(0, Int(value)) }
        return 0
    }

    private func timeInterval(from value: Any?) -> TimeInterval {
        if let number = value as? Double { return number }
        if let number = value as? Int { return TimeInterval(number) }
        return 0
    }

    private func intValue(_ value: Any?) -> Int? {
        if let number = value as? Int { return number }
        if let number = value as? Double { return Int(number) }
        return nil
    }
}

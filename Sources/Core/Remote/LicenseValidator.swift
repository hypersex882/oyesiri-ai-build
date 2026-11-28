import Foundation
import UIKit

/// Validación de licencias contra el worker de licencias del panel
/// (`/validate`). Contrato del sistema rx7licen:
///   POST { key: "Hyp-XXXXXXXXXXXXXXXX", udid: "<hex del dispositivo>" }
///   200 → { success, key, remaining, expires_at, activated_at, plan, days, duration_days }
///   403 → revoked/expired/other_device/paused/share_detected/banned/maintenance/udid_required/udid_invalid/ipa_mismatch
///   404 → not_found
///   429 → rate_limited
final class LicenseValidator {
    static let shared = LicenseValidator()

    private let session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 18
        config.timeoutIntervalForResource = 25
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.urlCache = nil
        config.httpShouldSetCookies = false
        return URLSession(configuration: config)
    }()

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
        guard let url = URL(string: RemoteConfig.licenseValidatePath, relativeTo: RemoteConfig.licenseBase) else {
            throw Failure.network
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json, text/plain, */*", forHTTPHeaderField: "Accept")
        request.setValue(RemoteConfig.licenseUserAgent, forHTTPHeaderField: "User-Agent")
        let payload: [String: Any] = [
            "key": key,
            "udid": deviceIdentifier
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload, options: [])

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw Failure.network
        }
        guard let http = response as? HTTPURLResponse else {
            throw Failure.network
        }
        let json = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] ?? [:]
        let errorCode = (json["error"] as? String)?.lowercased() ?? ""

        guard (200...299).contains(http.statusCode) else {
            switch errorCode {
            case "revoked": throw Failure.revoked
            case "expired": throw Failure.expired
            case "other_device": throw Failure.otherDevice
            case "paused", "share_detected": throw Failure.paused
            case "banned": throw Failure.banned
            case "maintenance": throw Failure.maintenance
            case "udid_required": throw Failure.udidRequired
            case "udid_invalid": throw Failure.udidInvalid
            case "ipa_mismatch": throw Failure.ipaMismatch
            case "rate_limited": throw Failure.rateLimited(retrySeconds(from: json))
            case "not_found": throw Failure.notFound
            default:
                if http.statusCode == 404 { throw Failure.notFound }
                if http.statusCode == 429 { throw Failure.rateLimited(retrySeconds(from: json)) }
                throw Failure.server(
                    (json["message"] as? String) ?? "El servidor de licencias rechazó la clave."
                )
            }
        }

        guard json["success"] as? Bool == true else {
            throw Failure.invalidKey
        }
        let expiresAt = timeInterval(from: json["expires_at"])
        let activatedAt = timeInterval(from: json["activated_at"])
        let durationDays = intValue(json["duration_days"]) ?? intValue(json["days"]) ?? 30
        let remaining = intValue(json["remaining"]) ?? 0
        let plan = (json["plan"] as? String) ?? "default"
        let canonicalKey = (json["key"] as? String) ?? ""
        return Result(
            plan: plan,
            expiresAt: expiresAt,
            activatedAt: activatedAt,
            durationDays: durationDays,
            remainingSeconds: remaining
        )
    }

    /// Identificador estable del dispositivo (UUID persistido en Keychain).
    private var deviceIdentifier: String {
        let stored = KeychainStore.string(for: "license.device.udid")
        if let stored, !stored.isEmpty { return stored }
        let newValue = UIDevice.current.identifierForVendor?.uuidString.lowercased()
            ?? UUID().uuidString.lowercased()
        _ = KeychainStore.setString(newValue, for: "license.device.udid")
        return newValue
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

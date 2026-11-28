import Foundation

/// Datos de licencia devueltos por el servidor. Nunca incluye la clave en claro.
struct RemoteLicense: Codable, Equatable {
    var plan: String
    var note: String
    var expiresAt: TimeInterval
    var keyMasked: String
    var activatedAt: TimeInterval?
    var durationDays: Int?

    var expiresDate: Date? {
        expiresAt > 0 ? Date(timeIntervalSince1970: expiresAt) : nil
    }

    var isActive: Bool {
        guard let date = expiresDate else { return true }
        return date > Date()
    }

    var remainingText: String {
        guard let date = expiresDate else { return "—" }
        let seconds = max(0, date.timeIntervalSinceNow)
        let days = Int(seconds) / 86400
        let hours = (Int(seconds) % 86400) / 3600
        return "\(days)d \(hours)h"
    }

    var durationText: String {
        guard let date = expiresDate else { return "—" }
        let seconds = max(0, date.timeIntervalSinceNow)
        let days = max(1, Int(ceil(seconds / 86400)))
        return "\(days)"
    }
}

/// Sesión remota cifrada y persistida en Keychain.
struct RemoteSession: Codable, Equatable {
    var sessionToken: String
    var deviceToken: String
    var csrf: String
    var role: String
    var owner: Bool
    var name: String
    var license: RemoteLicense?
    var expiresAt: TimeInterval
    var sessionId: String
    var savedAt: TimeInterval
    var studioAvailable: Bool = false
    /// UDID verificado; necesario para descifrar paquetes ligados a la sesión.
    var udid: String? = nil
    /// La sesión del servidor está ligada a la clave Secure Enclave de esta instalación.
    var deviceKeyBound: Bool = false

    var isExpired: Bool {
        expiresAt > 0 && Date(timeIntervalSince1970: expiresAt) < Date()
    }
}

/// Persistencia de la sesión en Keychain.
final class SessionStore {
    static let shared = SessionStore()
    private let storageKey = "remote.session.v2"

    func load() -> RemoteSession? {
        guard let data = KeychainStore.data(for: storageKey) else { return nil }
        guard var session = try? JSONDecoder().decode(RemoteSession.self, from: data) else {
            return nil
        }
        // Sesiones guardadas por versiones anteriores podían llevar una máscara
        // con el prefijo de la clave en claro: se normaliza antes de mostrarla.
        if var license = session.license {
            license.keyMasked = RemoteConfig.sanitizedLicenseMask(license.keyMasked)
            session.license = license
        }
        return session
    }

    func save(_ session: RemoteSession) {
        guard let data = try? JSONEncoder().encode(session) else { return }
        _ = KeychainStore.set(data, for: storageKey)
    }

    func clear() {
        KeychainStore.delete(storageKey)
    }
}

/// Estado de sincronización con el servidor para las pantallas.
enum RemoteSyncState: Equatable {
    case idle
    case syncing
    case applied
    case failed(String)

    var isSyncing: Bool {
        if case .syncing = self { return true }
        return false
    }

    var message: String? {
        switch self {
        case .idle: return nil
        case .syncing: return "Procesando en el servidor…"
        case .applied: return "Aplicado en el servidor"
        case .failed(let message): return message
        }
    }
}

/// Error de red/servidor con mensaje listo para mostrar.
struct RemoteError: LocalizedError {
    enum Code: Equatable {
        case network
        case server
        case unauthorized
        case invalidKey
        case expiredKey
        case licenseUnavailable
        case deviceLocked
        case rateLimited(Int)
        case totpRequired
        case studioDisabled
        case maintenance
        case badResponse
        case pinning
        case compromised
        case unknown
    }

    let code: Code
    let message: String
    /// Código `error` literal devuelto por el servidor (`invalid_uid`,
    /// `ff_api_not_configured`…). Es la única forma de distinguir los errores
    /// tipados de `/api/ff/*`, que `mapError` colapsa a `.server`.
    /// Aditivo con valor por defecto: las construcciones previas
    /// `RemoteError(code:message:)` siguen compilando igual.
    var serverCode: String? = nil

    var errorDescription: String? { message }

    var isCredentialIssue: Bool {
        switch code {
        case .invalidKey, .expiredKey, .deviceLocked, .licenseUnavailable:
            return true
        default:
            return false
        }
    }
}

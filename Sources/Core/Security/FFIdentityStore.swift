import Foundation

/// Identidad de Free Fire vinculada a esta instalación.
///
/// Se guarda **solo** en Keychain (`ff.identity.v1`), nunca en UserDefaults ni
/// en los logs. El UID completo no aparece en la interfaz: para eso está
/// `maskedUID`.
struct FFIdentity: Codable, Equatable {
    var uid: String
    var region: String
    var nickname: String?
    var avatarID: String?
    var linkedAt: TimeInterval
    /// Región real reportada por el proveedor (US/ID/IND…); opcional para
    /// mantener compatibilidad con identidades guardadas antes de 0.5.0.
    var accountRegion: String? = nil
    var regionSource: String? = nil
    /// Identidad creada en modo DEMO (se puede refrescar al configurar la key).
    var isDemo: Bool? = nil

    var regionValue: FFRegion? { FFRegion.from(region) }

    /// Solo para UI y logs: nunca el UID completo.
    var maskedUID: String { FFUID.masked(uid) }

    var displayName: String {
        if let nickname, !nickname.isEmpty { return nickname }
        return "UID " + maskedUID
    }

    func matches(uid: String, region: FFRegion) -> Bool {
        FFUID.normalize(self.uid) == FFUID.normalize(uid)
            && (regionValue == region || self.region.lowercased() == region.serverCode)
    }
}

/// Persistencia segura de la identidad FF. Reutiliza `KeychainStore`
/// (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`), igual que la sesión.
enum FFIdentityStore {
    static let storageKey = "ff.identity.v1"

    static func load() -> FFIdentity? {
        guard let data = KeychainStore.data(for: storageKey) else { return nil }
        guard let identity = try? JSONDecoder().decode(FFIdentity.self, from: data) else {
            // Dato corrupto o de una versión incompatible: se descarta.
            KeychainStore.delete(storageKey)
            return nil
        }
        // Una identidad sin UID válido no sirve para nada: se purga.
        let clean = FFUID.normalize(identity.uid)
        guard FFUID.isValid(clean) else {
            KeychainStore.delete(storageKey)
            return nil
        }
        return identity
    }

    @discardableResult
    static func save(_ identity: FFIdentity) -> Bool {
        guard FFUID.isValid(FFUID.normalize(identity.uid)) else { return false }
        guard let data = try? JSONEncoder().encode(identity) else { return false }
        return KeychainStore.set(data, for: storageKey)
    }

    static func clear() {
        KeychainStore.delete(storageKey)
    }

    static var hasIdentity: Bool {
        load() != nil
    }
}

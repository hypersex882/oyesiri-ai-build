import Foundation
import Security

/// Almacenamiento seguro en Keychain. La clave de licencia NO se guarda:
/// solo el token de sesión, el token de dispositivo, el CSRF y el resumen
/// de licencia enmascarado.
enum KeychainStore {
    private static let service = "com.oyesiri.app.secure"

    static func set(_ data: Data, for key: String) -> Bool {
        delete(key)
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
            kSecAttrSynchronizable as String: false
        ]
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    static func data(for key: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess else { return nil }
        return item as? Data
    }

    static func delete(_ key: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
        SecItemDelete(query as CFDictionary)
    }

    static func setString(_ value: String, for key: String) -> Bool {
        set(Data(value.utf8), for: key)
    }

    static func string(for key: String) -> String? {
        guard let data = data(for: key) else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Identificador estable del dispositivo (solo para cabeceras y diagnóstico).
    static var deviceUUID: String {
        let key = "device.uuid.v1"
        if let existing = string(for: key), !existing.isEmpty {
            return existing
        }
        let value = UUID().uuidString.lowercased()
        _ = setString(value, for: key)
        return value
    }
}

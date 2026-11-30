import CryptoKit
import Foundation

/// Clave de acuerdo P-256 por instalación para el cifrado E2E de paquetes.
///
/// El servidor cifra cada paquete a esta clave pública (ECDH efímero + HKDF +
/// AES-GCM). Ni siquiera robando el token de sesión se puede descifrar sin la
/// clave privada, que nunca sale del dispositivo (Secure Enclave si existe).
final class DeviceAgreement {
    static let shared = DeviceAgreement()

    private let lock = NSLock()
    private let account = "device.agreement.p256.v1"
    private var secureKey: SecureEnclave.P256.KeyAgreement.PrivateKey?
    private var softwareKey: P256.KeyAgreement.PrivateKey?
    private var cachedPublicKey: String?

    private init() {}

    /// Pública sin comprimir (65 bytes, 04||X||Y) en base64. Cadena vacía si
    /// el dispositivo no pudo crear la clave.
    var publicKeyBase64: String {
        lock.lock()
        defer { lock.unlock() }
        ensureKeyLocked()
        if let cachedPublicKey { return cachedPublicKey }
        let value: String
        if let secureKey {
            value = secureKey.publicKey.x963Representation.base64EncodedString()
        } else if let softwareKey {
            value = softwareKey.publicKey.x963Representation.base64EncodedString()
        } else {
            value = ""
        }
        cachedPublicKey = value
        return value
    }

    /// Descifra `nonce||ciphertext||tag` usando ECDH con la efímera del servidor.
    func decryptPackage(ephemeralPublicKey: Data, sealed: Data, kind: String) throws -> Data {
        lock.lock()
        defer { lock.unlock() }
        ensureKeyLocked()
        let ephemeral: P256.KeyAgreement.PublicKey
        do {
            ephemeral = try P256.KeyAgreement.PublicKey(x963Representation: ephemeralPublicKey)
        } catch {
            throw DeviceAgreementError.invalidEphemeralKey
        }
        let shared: SharedSecret
        if let secureKey {
            shared = try secureKey.sharedSecretFromKeyAgreement(with: ephemeral)
        } else if let softwareKey {
            shared = try softwareKey.sharedSecretFromKeyAgreement(with: ephemeral)
        } else {
            throw DeviceAgreementError.keyUnavailable
        }
        let symmetric = shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: Data("jarvis-package-ecdh-v1".utf8),
            sharedInfo: Data(("JARVIS-PACKAGE-" + kind).utf8),
            outputByteCount: 32
        )
        let box = try AES.GCM.SealedBox(combined: sealed)
        return try AES.GCM.open(box, using: symmetric, authenticating: ephemeralPublicKey)
    }

    /// Deriva la clave simétrica del sobre E2E de la API con la clave estática
    /// P-256 del servidor. La clave privada de esta instalación nunca sale
    /// del dispositivo (Secure Enclave si está disponible).
    func apiEnvelopeKey(serverPublicKeyBase64: String, info: String) -> SymmetricKey? {
        lock.lock()
        defer { lock.unlock() }
        ensureKeyLocked()
        guard let raw = Data(base64Encoded: serverPublicKeyBase64),
              let server = try? P256.KeyAgreement.PublicKey(x963Representation: raw) else {
            return nil
        }
        let shared: SharedSecret
        do {
            if let secureKey {
                shared = try secureKey.sharedSecretFromKeyAgreement(with: server)
            } else if let softwareKey {
                shared = try softwareKey.sharedSecretFromKeyAgreement(with: server)
            } else {
                return nil
            }
        } catch {
            return nil
        }
        return shared.hkdfDerivedSymmetricKey(
            using: SHA256.self,
            salt: Data("jarvis-api-e2e-v1".utf8),
            sharedInfo: Data(info.utf8),
            outputByteCount: 32
        )
    }

    private func ensureKeyLocked() {
        if secureKey != nil || softwareKey != nil { return }
        if let stored = KeychainStore.data(for: account) {
            if SecureEnclave.isAvailable,
               let key = try? SecureEnclave.P256.KeyAgreement.PrivateKey(dataRepresentation: stored) {
                secureKey = key
                return
            }
            if let key = try? P256.KeyAgreement.PrivateKey(rawRepresentation: stored) {
                softwareKey = key
                return
            }
            KeychainStore.delete(account)
        }
        if SecureEnclave.isAvailable,
           let key = try? SecureEnclave.P256.KeyAgreement.PrivateKey() {
            if KeychainStore.set(key.dataRepresentation, for: account) {
                secureKey = key
                return
            }
        }
        let key = P256.KeyAgreement.PrivateKey()
        if KeychainStore.set(key.rawRepresentation, for: account) {
            softwareKey = key
        }
    }
}

enum DeviceAgreementError: Error {
    case keyUnavailable
    case invalidEphemeralKey
}

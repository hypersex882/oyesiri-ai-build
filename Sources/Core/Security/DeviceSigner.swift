import CryptoKit
import Foundation
import Security

/// Clave P-256 por instalación. Intenta Secure Enclave; si no está disponible
/// (simulador), usa una P-256 de Keychain. La privada nunca sale del dispositivo.
final class DeviceSigner {
    static let shared = DeviceSigner()

    let publicKeyBase64: String
    private let signer: (Data) -> Data?

    private init() {
        let secureName = "device.p256.secure.v1"
        let softwareName = "device.p256.software.v1"

        if let data = KeychainStore.data(for: secureName),
           let key = try? SecureEnclave.P256.Signing.PrivateKey(dataRepresentation: data) {
            publicKeyBase64 = key.publicKey.rawRepresentation.base64EncodedString()
            signer = { data in
                (try? key.signature(for: data).derRepresentation)
            }
            return
        }
        if let data = KeychainStore.data(for: softwareName),
           let key = try? P256.Signing.PrivateKey(rawRepresentation: data) {
            publicKeyBase64 = key.publicKey.rawRepresentation.base64EncodedString()
            signer = { data in
                (try? key.signature(for: data).derRepresentation)
            }
            return
        }
        if let key = try? SecureEnclave.P256.Signing.PrivateKey() {
            _ = KeychainStore.set(key.dataRepresentation, for: secureName)
            publicKeyBase64 = key.publicKey.rawRepresentation.base64EncodedString()
            signer = { data in
                (try? key.signature(for: data).derRepresentation)
            }
            return
        }

        let key = P256.Signing.PrivateKey()
        _ = KeychainStore.set(key.rawRepresentation, for: softwareName)
        publicKeyBase64 = key.publicKey.rawRepresentation.base64EncodedString()
        signer = { data in
            (try? key.signature(for: data).derRepresentation)
        }
    }

    func signature(for data: Data) -> Data? {
        signer(data)
    }
}

import CryptoKit
import Foundation

/// Cadenas críticas del cliente. Los valores `enc1:` están cifrados con
/// AES-GCM; la clave se deriva en runtime de cuatro fragmentos. No evita que un
/// atacante con control del dispositivo vuelque la memoria, pero sí que los
/// hosts/rutas/claves públicas aparezcan como base64 o texto plano al hacer
/// `strings` o al desensamblar estáticamente.
enum Obfuscated {
    private static let keyParts = [
        "BDa8YhO1mgI=",
        "V/XknnQ6Ipc=",
        "NMpkRcOSqtk=",
        "hJ7nvvRuHHg="
    ]

    private static let key: SymmetricKey = {
        let material = keyParts.joined()
        let digest = SHA256.hash(data: Data(material.utf8))
        return SymmetricKey(data: Data(digest))
    }()

    static func string(_ value: String) -> String {
        if value.hasPrefix("enc1:") {
            let payload = String(value.dropFirst("enc1:".count))
            guard let combined = Data(base64Encoded: payload),
                  let box = try? AES.GCM.SealedBox(combined: combined),
                  let plain = try? AES.GCM.open(box, using: key),
                  let text = String(data: plain, encoding: .utf8) else {
                return ""
            }
            return text
        }
        guard let data = Data(base64Encoded: value),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func url(_ value: String) -> URL {
        let decoded = string(value)
        if let url = URL(string: decoded), !decoded.isEmpty {
            return url
        }
        return URL(string: "https://example.invalid")!
    }
}

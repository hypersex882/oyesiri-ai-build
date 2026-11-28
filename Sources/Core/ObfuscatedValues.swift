import Foundation

/// Decodificador de cadenas estáticas de configuración.
///
/// La build pública no debe exponer endpoints/licencia en claro al hacer
/// `strings`; las cadenas viajan en base64 y se decodifican en runtime.
/// No es criptografía: solo evita la lectura trivial del binario.
enum Obfuscated {
    static func string(_ value: String) -> String {
        guard let data = Data(base64Encoded: value),
              let text = String(data: data, encoding: .utf8) else { return "" }
        return text
    }

    static func url(_ value: String) -> URL {
        if let url = URL(string: string(value)), !string(value).isEmpty {
            return url
        }
        return URL(string: "https://example.invalid")!
    }
}

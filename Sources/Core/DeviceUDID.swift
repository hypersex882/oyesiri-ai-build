import Foundation
import UIKit

/// Identificador estable del dispositivo que el cliente envía al dueño del
/// Estudio para que lo apruebe. iOS no expone el UDID de hardware a apps de
/// terceros; este es el identificador persistente (IDFV/Keychain) que usa la app.
enum DeviceUDID {
    private static let key = "udid.v1"

    static var value: String {
        if let stored = KeychainStore.string(for: key), !stored.isEmpty {
            return stored
        }
        let identifier: String
        if let idfv = UIDevice.current.identifierForVendor?.uuidString, !idfv.isEmpty {
            identifier = idfv.uppercased()
        } else {
            identifier = UUID().uuidString.uppercased()
        }
        _ = KeychainStore.setString(identifier, for: key)
        return identifier
    }

    /// Versión legible: grupos de 8 caracteres.
    static var display: String {
        let clean = value.replacingOccurrences(of: "-", with: "").uppercased()
        guard clean.count > 8 else { return clean }
        var groups: [String] = []
        var index = clean.startIndex
        while index < clean.endIndex {
            let end = clean.index(index, offsetBy: 8, limitedBy: clean.endIndex) ?? clean.endIndex
            groups.append(String(clean[index..<end]))
            index = end
        }
        return groups.joined(separator: " ")
    }

    static var canonical: String {
        value.replacingOccurrences(of: "-", with: "").uppercased()
    }
}

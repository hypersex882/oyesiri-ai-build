import Foundation

/// Formateo de datos para la interfaz. Español de España, sin dependencias.
enum Formatting {
    private static let months: [String] = [
        "ene", "feb", "mar", "abr", "may", "jun",
        "jul", "ago", "sep", "oct", "nov", "dic"
    ]

    /// Bytes a texto legible: "842 KB", "2,4 GB".
    static func bytes(_ value: Int64) -> String {
        let kb = 1024.0
        let mb = kb * 1024.0
        let gb = mb * 1024.0
        let amount = Double(max(0, value))
        if amount >= gb {
            return decimal(amount / gb) + " GB"
        }
        if amount >= mb {
            return decimal(amount / mb) + " MB"
        }
        if amount >= kb {
            return decimal(amount / kb) + " KB"
        }
        return "\(Int(amount)) B"
    }

    /// Número con una decimal y coma: "2,4".
    static func decimal(_ value: Double) -> String {
        let rounded = (value * 10).rounded() / 10
        let text = String(format: "%.1f", rounded)
        return text.replacingOccurrences(of: ".", with: ",")
    }

    static func percent(_ value: Double) -> String {
        let clamped = max(0.0, min(1.0, value))
        return "\(Int((clamped * 100).rounded()))%"
    }

    /// "12 nov".
    static func shortDate(_ date: Date) -> String {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: date)
        let month = calendar.component(.month, from: date)
        return "\(day) \(months[max(0, min(months.count - 1, month - 1))])"
    }

    /// "12/11 · 21:05".
    static func timestamp(_ date: Date) -> String {
        let calendar = Calendar.current
        let day = calendar.component(.day, from: date)
        let month = calendar.component(.month, from: date)
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)
        return "\(two(day))/\(two(month)) · \(two(hour)):\(two(minute))"
    }

    static func two(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }

    /// Tamaño aproximado de un `Data` para la UI.
    static func dataSize(_ data: Data) -> String {
        bytes(Int64(data.count))
    }
}

import Foundation

/// Estado del sistema de activación de parches.
enum ActivationState: Equatable {
    case inactive
    case preparing
    case ready
    case activating
    case active
    case deactivating
    case unsupported(String)
    case failed(String)

    var isBusy: Bool {
        self == .preparing || self == .activating || self == .deactivating
    }

    var isActive: Bool {
        self == .active
    }

    var isReady: Bool {
        self == .ready
    }

    var titleKey: String {
        switch self {
        case .inactive: return "DESACTIVADO"
        case .preparing: return "PREPARANDO…"
        case .ready: return "LISTO"
        case .activating: return "ACTIVANDO…"
        case .active: return "ACTIVO"
        case .deactivating: return "DESACTIVANDO…"
        case .unsupported: return "NO COMPATIBLE"
        case .failed: return "ERROR"
        }
    }

    var detailKey: String {
        switch self {
        case .inactive:
            return "Juego original. Elige Aim y Holo, espera LISTO y pulsa ACTIVAR en el 40%."
        case .preparing:
            return "Generando el paquete y respaldando los originales…"
        case .ready:
            return "Paquete generado y originales respaldados. Pulsa ACTIVAR en el 40% de carga."
        case .activating:
            return "Escribiendo los parches en el juego…"
        case .active:
            return "Parches aplicados. Entra a la partida; desactiva en el lobby para restaurar."
        case .deactivating:
            return "Restaurando los archivos originales…"
        case .unsupported(let message):
            return message
        case .failed(let message):
            return message
        }
    }
}

enum LoginStage {
    case license
    case udid
}

enum VoiceCommand: String {
    case activate
    case deactivate
}

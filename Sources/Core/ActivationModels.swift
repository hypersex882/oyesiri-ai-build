import Foundation

/// Estado del sistema de activación de parches (Fase 1: preparación en servidor).
enum ActivationState: Equatable {
    case inactive
    case preparing
    case ready
    case deactivating
    case failed(String)

    var isBusy: Bool {
        self == .preparing || self == .deactivating
    }

    var isActive: Bool {
        self == .ready
    }

    var titleKey: String {
        switch self {
        case .inactive: return "DESACTIVADO"
        case .preparing: return "PREPARANDO…"
        case .ready: return "PREPARADO"
        case .deactivating: return "DESACTIVANDO…"
        case .failed: return "ERROR"
        }
    }

    var detailKey: String {
        switch self {
        case .inactive:
            return "Sin parches aplicados. El juego está en su estado original."
        case .preparing:
            return "Generando la configuración en el servidor del Estudio…"
        case .ready:
            return "Configuración generada en el servidor. La inyección en el juego se activará al conectar el túnel (fase 2)."
        case .deactivating:
            return "Restaurando el estado original…"
        case .failed(let message):
            return message
        }
    }
}

enum VoiceCommand {
    case activate
    case deactivate
}

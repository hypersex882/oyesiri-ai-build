import Foundation

/// Pestañas principales de JARVIS.
///
/// 0.10.24: Aim · ESP · Estado · Skins · Config.
/// «ESP» va justo al lado de Aim (es donde se usará el módulo).
/// «Funciones» sigue dentro de Config → Herramientas → Funciones.
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case esp
    case estado
    case skins
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .esp: return "ESP"
        case .estado: return "Estado"
        case .skins: return "Skins"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .esp: return "eye"
        case .estado: return "chart.bar"
        case .skins: return "tshirt"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .esp: return "eye.fill"
        case .estado: return "chart.bar.fill"
        case .skins: return "tshirt.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

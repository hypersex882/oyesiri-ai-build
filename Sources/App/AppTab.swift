import Foundation

/// Pestañas principales de JARVIS.
///
/// 0.10.23: Aim · Estado · Skins · ESP · Config.
/// «Funciones» deja de ser pestaña de primer nivel y pasa a Config →
/// Herramientas → Funciones (misma pantalla, se abre a pantalla completa).
/// El hueco que deja en la barra inferior lo ocupa la nueva pestaña «ESP».
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case estado
    case skins
    case esp
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .estado: return "Estado"
        case .skins: return "Skins"
        case .esp: return "ESP"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .estado: return "chart.bar"
        case .skins: return "tshirt"
        case .esp: return "eye"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .estado: return "chart.bar.fill"
        case .skins: return "tshirt.fill"
        case .esp: return "eye.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

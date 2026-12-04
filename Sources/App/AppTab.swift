import Foundation

/// Pestañas principales de JARVIS.
///
/// 0.10.19: nuevo orden — Aim · Estado · Skins · Funciones · Config.
/// «Estado» (perfil/estadísticas de Free Fire) sale del hub de Funciones y pasa
/// a ser pestaña de primer nivel. La antigua pestaña Holo Arma sigue integrada
/// en la tarjeta de Holo de Aim.
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case estado
    case skins
    case funciones
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .estado: return "Estado"
        case .skins: return "Skins"
        case .funciones: return "Funciones"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .estado: return "chart.bar"
        case .skins: return "tshirt"
        case .funciones: return "square.grid.2x2"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .estado: return "chart.bar.fill"
        case .skins: return "tshirt.fill"
        case .funciones: return "square.grid.2x2.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

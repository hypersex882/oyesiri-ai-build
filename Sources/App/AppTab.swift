import Foundation

/// Pestañas principales de JARVIS.
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case holoArm
    case funciones
    case skins
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .holoArm: return "Holo Arma"
        case .funciones: return "Funciones"
        case .skins: return "Skins"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "wand.and.stars"
        case .funciones: return "square.grid.2x2"
        case .skins: return "tshirt"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "wand.and.stars"
        case .funciones: return "square.grid.2x2.fill"
        case .skins: return "tshirt.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

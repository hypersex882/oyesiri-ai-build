import Foundation

/// Pestañas principales de JARVIS.
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case aim
    case holoArm
    case skins
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Inicio"
        case .aim: return "Aim"
        case .holoArm: return "Holo Arma"
        case .skins: return "Skins"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .aim: return "viewfinder"
        case .holoArm: return "target"
        case .skins: return "tshirt"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .home: return "house.fill"
        case .aim: return "viewfinder"
        case .holoArm: return "target"
        case .skins: return "tshirt.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

import Foundation

/// Pestañas principales de JARVIS.
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case holoArm
    case holoPj
    case skins
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .holoArm: return "Holo Arma"
        case .holoPj: return "Holo PJ"
        case .skins: return "Skins"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "wand.and.stars"
        case .holoPj: return "figure.stand"
        case .skins: return "tshirt"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "wand.and.stars"
        case .holoPj: return "figure.stand"
        case .skins: return "tshirt.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

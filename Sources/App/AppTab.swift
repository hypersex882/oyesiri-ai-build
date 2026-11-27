import Foundation

/// Pestañas principales de OYE SIRI.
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
        case .holoArm: return "Holo ARM"
        case .holoPj: return "Holo PJ"
        case .skins: return "Skins"
        case .cofing: return "Cofing"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "shield.lefthalf.filled"
        case .holoPj: return "figure.stand"
        case .skins: return "tshirt"
        case .cofing: return "slider.horizontal.3"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .holoArm: return "shield.lefthalf.filled"
        case .holoPj: return "figure.stand"
        case .skins: return "tshirt.fill"
        case .cofing: return "slider.horizontal.3"
        }
    }
}

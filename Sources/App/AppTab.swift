import Foundation

/// Pestañas principales de JARVIS.
///
/// 0.10.17: la pestaña «Holo Arma» desaparece del tab bar. Toda la selección
/// del Holo vive ahora en la mini-tarjeta de la pantalla Aim, junto al Aim.
enum AppTab: String, CaseIterable, Identifiable {
    case aim
    case funciones
    case skins
    case cofing

    var id: String { rawValue }

    var title: String {
        switch self {
        case .aim: return "Aim"
        case .funciones: return "Funciones"
        case .skins: return "Skins"
        case .cofing: return "Config"
        }
    }

    var icon: String {
        switch self {
        case .aim: return "viewfinder"
        case .funciones: return "square.grid.2x2"
        case .skins: return "tshirt"
        case .cofing: return "gearshape.fill"
        }
    }

    var selectedIcon: String {
        switch self {
        case .aim: return "viewfinder"
        case .funciones: return "square.grid.2x2.fill"
        case .skins: return "tshirt.fill"
        case .cofing: return "gearshape.fill"
        }
    }
}

import Foundation

/// Pestañas principales de OYE SIRI.
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case files
    case patches
    case wallpapers
    case settings

    var id: String { rawValue }

    var title: String {
        switch self {
        case .home: return "Funciones"
        case .files: return "Archivos"
        case .patches: return "Parches"
        case .wallpapers: return "Fondos"
        case .settings: return "Ajustes"
        }
    }

    var icon: String {
        switch self {
        case .home: return "house"
        case .files: return "folder"
        case .patches: return "rectangle.stack"
        case .wallpapers: return "photo"
        case .settings: return "gearshape"
        }
    }

    var selectedIcon: String {
        switch self {
        case .home: return "house.fill"
        case .files: return "folder.fill"
        case .patches: return "rectangle.stack.fill"
        case .wallpapers: return "photo.fill"
        case .settings: return "gearshape.fill"
        }
    }
}

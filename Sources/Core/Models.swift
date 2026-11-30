import Foundation
import SwiftUI

// MARK: - Sesión y licencia

enum LicenseStep: Equatable {
    case idle
    case verifying
    case offline
    case invalid
    case expired
    /// La sesión estaba ligada a otra firma/clave de instalación; hay que
    /// volver a validar la licencia para registrar la clave actual.
    case sessionExpired
    case success
}

struct LicenseSession: Equatable {
    let key: String
    let isDemo: Bool
    let activatedAt: Date
    let expiresAt: Date
}

// MARK: - Dispositivo y acceso

enum AccessStatus: String {
    case ready
    case pending
    case denied

    var title: String {
        switch self {
        case .ready: return "Listo"
        case .pending: return "Pendiente"
        case .denied: return "Sin acceso"
        }
    }
}

struct DeviceInfo: Equatable {
    var model: String
    var systemName: String
    var freeBytes: Int64
    var appGroupActive: Bool
    var backendConnected: Bool
    var kernel: String
}

// MARK: - Archivos

enum ContainerTint: String, Hashable {
    case red
    case violet
    case teal
    case amber
    case blue
    case slate
}

enum FileKind: String, Hashable {
    case json
    case text
    case database
    case image
    case plist
    case binary

    var systemImage: String {
        switch self {
        case .json: return "curlybraces"
        case .text: return "doc.text"
        case .database: return "cylinder.split.1x2"
        case .image: return "photo"
        case .plist: return "list.bullet.rectangle"
        case .binary: return "shippingbox"
        }
    }

    static func from(extension ext: String) -> FileKind {
        switch ext.lowercased() {
        case "json": return .json
        case "txt", "md": return .text
        case "db", "sqlite": return .database
        case "png", "jpg", "jpeg", "heic": return .image
        case "plist": return .plist
        default: return .binary
        }
    }
}

struct FileItem: Identifiable, Hashable {
    let id: UUID
    let name: String
    let kind: FileKind
    let bytes: Int64
    let path: String

    var systemImage: String { kind.systemImage }
}

struct AppFolder: Identifiable, Hashable {
    let id: UUID
    let name: String
    let detail: String
    let files: [FileItem]
}

struct AppContainer: Identifiable, Hashable {
    let id: UUID
    let name: String
    let bundleID: String
    let bytes: Int64
    let tint: ContainerTint
    let folders: [AppFolder]
}

// MARK: - Parches

enum PatchStatus: String, Hashable {
    case saved
    case applied

    var title: String {
        switch self {
        case .saved: return "Guardado"
        case .applied: return "Aplicado"
        }
    }
}

struct PatchRule: Identifiable, Hashable {
    let id: UUID
    let bundleID: String
    let path: String
}

struct PatchProject: Identifiable, Hashable {
    let id: UUID
    var name: String
    var bundleID: String
    var rules: [PatchRule]
    var status: PatchStatus
    var updated: Date
    var accentHex: UInt32
}

enum PatchFilter: String, CaseIterable, Identifiable {
    case all
    case saved
    case applied

    var id: String { rawValue }

    var title: String {
        switch self {
        case .all: return "Todos"
        case .saved: return "Guardados"
        case .applied: return "Aplicados"
        }
    }
}

// MARK: - Fondos

struct WallpaperPackage: Identifiable, Hashable {
    let id: UUID
    var name: String
    var colors: [UInt32]
    var variants: Int
    var bytes: Int64
    var installed: Bool
    var imageData: Data?
    var summary: String
}

// MARK: - Limpieza y backups

struct CacheGroup: Identifiable, Hashable {
    let id: UUID
    let name: String
    let bytes: Int64
}

struct BackupRecord: Identifiable, Hashable {
    let id: UUID
    let name: String
    let date: Date
    let bytes: Int64
}

// MARK: - Registros

enum LogKind: String, Hashable {
    case info
    case success
    case warning

    var systemImage: String {
        switch self {
        case .info: return "info.circle"
        case .success: return "checkmark.circle"
        case .warning: return "exclamationmark.triangle"
        }
    }
}

struct LogEntry: Identifiable, Hashable {
    let id: UUID
    let text: String
    let date: Date
    let kind: LogKind
}

// MARK: - Gestalt y repositorios

struct GestaltSetting: Identifiable, Hashable {
    let id: UUID
    let title: String
    let subtitle: String
    var isOn: Bool
}

struct RepositorySource: Identifiable, Hashable {
    let id: UUID
    let name: String
    let url: String
    var isAdded: Bool
}

// MARK: - Actualización

struct UpdateInfo: Equatable {
    var installedVersion: String
    var latestVersion: String
    var notes: [String]
    var isUpdateAvailable: Bool
}

// MARK: - Preferencias de interfaz

enum ThemeMode: String, CaseIterable, Identifiable {
    case dark
    case light
    case system

    var id: String { rawValue }

    var title: String {
        switch self {
        case .dark: return "Oscuro"
        case .light: return "Claro"
        case .system: return "Sistema"
        }
    }

    var colorScheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

enum AppLanguage: String, CaseIterable, Identifiable {
    case spanish = "es"
    case english = "en"
    case vietnamese = "vi"
    case chinese = "zh-Hans"
    case portuguese = "pt"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .spanish: return "Español"
        case .english: return "English"
        case .vietnamese: return "Tiếng Việt"
        case .chinese: return "简体中文"
        case .portuguese: return "Português"
        }
    }

    var shortTitle: String {
        switch self {
        case .spanish: return "ES"
        case .english: return "EN"
        case .vietnamese: return "VI"
        case .chinese: return "中文"
        case .portuguese: return "PT"
        }
    }
}

// MARK: - Hojas y avisos

enum RiskKind: String, Hashable {
    case applyPatch
    case restorePatch
    case resetDemo
    case signOut
}

struct RiskRequest: Identifiable, Equatable {
    let id: UUID
    let title: String
    let message: String
    let confirmTitle: String
    let kind: RiskKind
    let patchID: UUID?
}

enum AppSheet: Identifiable {
    case logs
    case search
    case backup
    case gestalt
    case update
    case diagnostics
    case about
    case license
    case buy
    case risk(RiskRequest)
    case patchDetail(UUID)
    case wallpaperDetail(UUID)
    case fileActions(FileItem)

    var id: String {
        switch self {
        case .logs: return "logs"
        case .search: return "search"
        case .backup: return "backup"
        case .gestalt: return "gestalt"
        case .update: return "update"
        case .diagnostics: return "diagnostics"
        case .about: return "about"
        case .license: return "license"
        case .buy: return "buy"
        case .risk(let request): return "risk-\(request.id.uuidString)"
        case .patchDetail(let id): return "patch-\(id.uuidString)"
        case .wallpaperDetail(let id): return "wallpaper-\(id.uuidString)"
        case .fileActions(let file): return "file-\(file.id.uuidString)"
        }
    }
}

enum ToastStyle: Equatable {
    case info
    case success
    case error

    var systemImage: String {
        switch self {
        case .info: return "info.circle.fill"
        case .success: return "checkmark.circle.fill"
        case .error: return "exclamationmark.triangle.fill"
        }
    }

    var tint: Color {
        switch self {
        case .info: return Tokens.textSecondary
        case .success: return Tokens.success
        case .error: return Tokens.danger
        }
    }
}

struct ToastMessage: Identifiable, Equatable {
    let id: UUID
    let text: String
    let style: ToastStyle
}

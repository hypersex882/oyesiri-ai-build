import Foundation

// MARK: - Protocolos de integración
// P0 usa Mock*. En P1 estas mismas interfaces envolverán la lógica real de 3106
// (contenedores, parches, limpieza, backups, fondos, gestalt, licencia, update).

protocol ContainerAccessing {
    func loadContainers() throws -> [AppContainer]
}

protocol PatchEngine {
    func loadPatches() throws -> [PatchProject]
    func apply(_ patch: PatchProject) throws
    func restore(_ patch: PatchProject) throws
}

protocol CleanerEngine {
    func scan() throws -> [CacheGroup]
    func clean(_ groups: [CacheGroup]) throws
}

protocol BackupEngine {
    func loadBackups() throws -> [BackupRecord]
    func createBackup(named name: String) throws -> BackupRecord
}

protocol WallpaperEngine {
    func loadWallpapers() throws -> [WallpaperPackage]
    func install(_ package: WallpaperPackage) throws
    func restoreAll() throws
}

protocol GestaltEngine {
    func loadSettings() throws -> [GestaltSetting]
    func save(_ settings: [GestaltSetting]) throws
}

protocol LicenseServicing {
    func activate(key: String) throws -> LicenseSession
}

protocol UpdateServicing {
    func checkForUpdate() throws -> UpdateInfo
}

/// Composición de dependencias de la app.
struct AppEnvironment {
    let containers: ContainerAccessing
    let patches: PatchEngine
    let cleaner: CleanerEngine
    let backups: BackupEngine
    let wallpapers: WallpaperEngine
    let gestalt: GestaltEngine
    let license: LicenseServicing
    let updates: UpdateServicing

    /// Entorno de demostración (P0). Todo devuelve datos mock.
    static var mock: AppEnvironment { MockEnvironment.shared }

    /// Entorno de producción: stubs documentados hasta P1.
    static var live: AppEnvironment { LiveEnvironment.shared }
}

/// Implementación mock completa: la usa la app en P0.
enum MockEnvironment {
    static let shared = AppEnvironment(
        containers: MockContainerAccess(),
        patches: MockPatchEngine(),
        cleaner: MockCleanerEngine(),
        backups: MockBackupEngine(),
        wallpapers: MockWallpaperEngine(),
        gestalt: MockGestaltEngine(),
        license: MockLicenseService(),
        updates: MockUpdateService()
    )
}

/// Error común de los stubs de producción.
struct NotImplementedError: LocalizedError {
    let feature: String

    var errorDescription: String? {
        "«\(feature)» todavía no está conectada en P0 (ver P1 en el plan)."
    }
}

/// Stubs de producción. Documentados: no hay lógica real en P0.
enum LiveEnvironment {
    static let shared = AppEnvironment(
        containers: LiveContainerAccess(),
        patches: LivePatchEngine(),
        cleaner: LiveCleanerEngine(),
        backups: LiveBackupEngine(),
        wallpapers: LiveWallpaperEngine(),
        gestalt: LiveGestaltEngine(),
        license: LiveLicenseService(),
        updates: LiveUpdateService()
    )
}

final class LiveContainerAccess: ContainerAccessing {
    func loadContainers() throws -> [AppContainer] {
        throw NotImplementedError(feature: "ContainerAccessing.loadContainers")
    }
}

final class LivePatchEngine: PatchEngine {
    func loadPatches() throws -> [PatchProject] {
        throw NotImplementedError(feature: "PatchEngine.loadPatches")
    }

    func apply(_ patch: PatchProject) throws {
        throw NotImplementedError(feature: "PatchEngine.apply")
    }

    func restore(_ patch: PatchProject) throws {
        throw NotImplementedError(feature: "PatchEngine.restore")
    }
}

final class LiveCleanerEngine: CleanerEngine {
    func scan() throws -> [CacheGroup] {
        throw NotImplementedError(feature: "CleanerEngine.scan")
    }

    func clean(_ groups: [CacheGroup]) throws {
        throw NotImplementedError(feature: "CleanerEngine.clean")
    }
}

final class LiveBackupEngine: BackupEngine {
    func loadBackups() throws -> [BackupRecord] {
        throw NotImplementedError(feature: "BackupEngine.loadBackups")
    }

    func createBackup(named name: String) throws -> BackupRecord {
        throw NotImplementedError(feature: "BackupEngine.createBackup")
    }
}

final class LiveWallpaperEngine: WallpaperEngine {
    func loadWallpapers() throws -> [WallpaperPackage] {
        throw NotImplementedError(feature: "WallpaperEngine.loadWallpapers")
    }

    func install(_ package: WallpaperPackage) throws {
        throw NotImplementedError(feature: "WallpaperEngine.install")
    }

    func restoreAll() throws {
        throw NotImplementedError(feature: "WallpaperEngine.restoreAll")
    }
}

final class LiveGestaltEngine: GestaltEngine {
    func loadSettings() throws -> [GestaltSetting] {
        throw NotImplementedError(feature: "GestaltEngine.loadSettings")
    }

    func save(_ settings: [GestaltSetting]) throws {
        throw NotImplementedError(feature: "GestaltEngine.save")
    }
}

final class LiveLicenseService: LicenseServicing {
    func activate(key: String) throws -> LicenseSession {
        throw NotImplementedError(feature: "LicenseServicing.activate")
    }
}

final class LiveUpdateService: UpdateServicing {
    func checkForUpdate() throws -> UpdateInfo {
        throw NotImplementedError(feature: "UpdateServicing.checkForUpdate")
    }
}

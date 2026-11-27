import Foundation

// MARK: - Implementaciones mock de los motores (P0)

final class MockContainerAccess: ContainerAccessing {
    func loadContainers() throws -> [AppContainer] {
        MockData.containers
    }
}

final class MockPatchEngine: PatchEngine {
    private var store: [PatchProject] = MockData.patches

    func loadPatches() throws -> [PatchProject] {
        store
    }

    func apply(_ patch: PatchProject) throws {
        update(patch, status: .applied)
    }

    func restore(_ patch: PatchProject) throws {
        update(patch, status: .saved)
    }

    private func update(_ patch: PatchProject, status: PatchStatus) {
        guard let index = store.firstIndex(where: { $0.id == patch.id }) else { return }
        store[index].status = status
        store[index].updated = Date()
    }
}

final class MockCleanerEngine: CleanerEngine {
    private var store: [CacheGroup] = MockData.cacheGroups

    func scan() throws -> [CacheGroup] {
        store
    }

    func clean(_ groups: [CacheGroup]) throws {
        let ids = Set(groups.map { $0.id })
        store = store.filter { !ids.contains($0.id) }
    }
}

final class MockBackupEngine: BackupEngine {
    private var store: [BackupRecord] = []

    func loadBackups() throws -> [BackupRecord] {
        store
    }

    func createBackup(named name: String) throws -> BackupRecord {
        let cleaned = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let record = BackupRecord(
            id: UUID(),
            name: cleaned.isEmpty ? "Copia de seguridad" : cleaned,
            date: Date(),
            bytes: 90_177_536
        )
        store.insert(record, at: 0)
        return record
    }
}

final class MockWallpaperEngine: WallpaperEngine {
    private var store: [WallpaperPackage] = MockData.wallpapers

    func loadWallpapers() throws -> [WallpaperPackage] {
        store
    }

    func install(_ package: WallpaperPackage) throws {
        guard let index = store.firstIndex(where: { $0.id == package.id }) else { return }
        store[index].installed = true
    }

    func restoreAll() throws {
        for index in store.indices {
            store[index].installed = false
        }
    }
}

final class MockGestaltEngine: GestaltEngine {
    private var store: [GestaltSetting] = MockData.gestalt

    func loadSettings() throws -> [GestaltSetting] {
        store
    }

    func save(_ settings: [GestaltSetting]) throws {
        store = settings
    }
}

final class MockLicenseService: LicenseServicing {
    func activate(key: String) throws -> LicenseSession {
        LicenseSession(
            key: key,
            isDemo: false,
            activatedAt: Date(),
            expiresAt: Date().addingTimeInterval(365 * 86_400)
        )
    }
}

final class MockUpdateService: UpdateServicing {
    func checkForUpdate() throws -> UpdateInfo {
        var info = MockData.update
        info.isUpdateAvailable = true
        return info
    }
}

import Foundation
import UIKit

/// Flujos simulados de P0: parches, caché, fondos, backups, repos, gestalt,
/// actualización y reset. Todos con retardo artificial y sin escrituras reales.
extension AppState {

    // MARK: - Utilidad de progreso

    func runProgress(
        steps: Int,
        interval: Double,
        onStep: @escaping (Double) -> Void,
        onDone: @escaping () -> Void
    ) {
        let total = max(1, steps)
        var current = 0
        func tick() {
            current += 1
            onStep(Double(current) / Double(total))
            if current >= total {
                onDone()
                return
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + interval) {
                tick()
            }
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + interval) {
            tick()
        }
    }

    // MARK: - Parches

    func runPatchFlow(patchID: UUID, applying: Bool) {
        guard busyPatchID == nil, patches.contains(where: { $0.id == patchID }) else { return }
        guard let name = patches.first(where: { $0.id == patchID })?.name else { return }
        busyPatchID = patchID
        patchProgress = 0
        patchBusyTitle = applying ? "Aplicando parche…" : "Restaurando originales…"
        appendLog(applying ? "Aplicando parche «\(name)»…" : "Restaurando originales de «\(name)»…", kind: .info)

        runProgress(steps: 12, interval: 0.09, onStep: { [weak self] value in
            self?.patchProgress = value
        }, onDone: { [weak self] in
            guard let self = self else { return }
            guard let index = self.patches.firstIndex(where: { $0.id == patchID }) else { return }
            let patch = self.patches[index]
            if applying {
                try? self.environment.patches.apply(patch)
            } else {
                try? self.environment.patches.restore(patch)
            }
            self.patches[index].status = applying ? .applied : .saved
            self.patches[index].updated = Date()
            self.busyPatchID = nil
            self.patchProgress = 0
            self.patchBusyTitle = ""
            let message = applying ? "Parche aplicado · \(name)" : "Originales restaurados · \(name)"
            self.appendLog(message, kind: .success)
            self.showToast(message, style: .success)
        })
    }

    // MARK: - Limpieza

    func scanCache() {
        guard !cacheScanning, !cacheCleaning else { return }
        cacheScanning = true
        cacheProgress = 0
        appendLog("Escaneando caché…", kind: .info)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            guard let self = self else { return }
            let groups = (try? self.environment.cleaner.scan()) ?? []
            self.cacheGroups = groups
            self.cacheTotalBytes = groups.reduce(Int64(0)) { $0 + $1.bytes }
            self.cacheFreedBytes = 0
            self.cacheScanning = false
            self.appendLog("Escaneo completado · \(groups.count) grupos", kind: .success)
            self.showToast("Escaneo completado", style: .success)
        }
    }

    func cleanCache() {
        guard !cacheScanning, !cacheCleaning, cacheTotalBytes > 0 else { return }
        cacheCleaning = true
        let original = cacheTotalBytes
        appendLog("Liberando espacio…", kind: .info)
        runProgress(steps: 10, interval: 0.08, onStep: { [weak self] value in
            guard let self = self else { return }
            self.cacheProgress = value
            self.cacheTotalBytes = Int64(Double(original) * (1.0 - value))
        }, onDone: { [weak self] in
            guard let self = self else { return }
            let groups = self.cacheGroups
            try? self.environment.cleaner.clean(groups)
            self.cacheTotalBytes = 0
            self.cacheFreedBytes = original
            self.cacheGroups = []
            self.cacheProgress = 0
            self.cacheCleaning = false
            let text = Formatting.bytes(original)
            self.appendLog("Limpieza completada · \(text) liberados", kind: .success)
            self.showToast("\(text) liberados", style: .success)
        })
    }

    // MARK: - Fondos

    func installWallpaper(_ package: WallpaperPackage) {
        guard installingWallpaperID == nil else { return }
        installingWallpaperID = package.id
        wallpaperProgress = 0
        appendLog("Instalando fondo «\(package.name)»…", kind: .info)
        runProgress(steps: 8, interval: 0.14, onStep: { [weak self] value in
            self?.wallpaperProgress = value
        }, onDone: { [weak self] in
            guard let self = self else { return }
            try? self.environment.wallpapers.install(package)
            if let index = self.wallpapers.firstIndex(where: { $0.id == package.id }) {
                self.wallpapers[index].installed = true
            }
            self.installingWallpaperID = nil
            self.wallpaperProgress = 0
            self.dismissSheet()
            self.appendLog("Fondo instalado · \(package.name)", kind: .success)
            self.showToast("Fondo instalado · \(package.name)", style: .success)
        })
    }

    func restoreWallpapers() {
        try? environment.wallpapers.restoreAll()
        for index in wallpapers.indices {
            wallpapers[index].installed = false
        }
        dismissSheet()
        appendLog("Fondos restaurados", kind: .info)
        showToast("Fondos restaurados")
    }

    func importWallpaper(image: UIImage) {
        guard let data = image.jpegData(compressionQuality: 0.82) else {
            showToast("No se pudo leer la imagen", style: .error)
            return
        }
        let package = WallpaperPackage(
            id: UUID(),
            name: "Importado \(wallpapers.count + 1)",
            colors: [0xFF4D5E, 0x8E0F1E, 0x07050A],
            variants: 1,
            bytes: Int64(data.count),
            installed: false,
            imageData: data,
            summary: "Imagen importada del dispositivo."
        )
        wallpapers.insert(package, at: 0)
        appendLog("Imagen importada · \(package.name)", kind: .success)
        showToast("Imagen añadida a Fondos", style: .success)
        present(.wallpaperDetail(package.id))
    }

    // MARK: - Backups

    func createBackup(name: String) {
        guard backupProgressStep == 0 else { return }
        let cleanName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        backupProgressStep = 1
        appendLog("Creando copia de seguridad…", kind: .info)
        runProgress(steps: 3, interval: 0.45, onStep: { [weak self] value in
            guard let self = self else { return }
            self.backupProgressStep = max(1, min(3, Int((value * 3.0).rounded())))
        }, onDone: { [weak self] in
            guard let self = self else { return }
            let record = (try? self.environment.backups.createBackup(named: cleanName))
                ?? BackupRecord(
                    id: UUID(),
                    name: cleanName.isEmpty ? "Copia de seguridad" : cleanName,
                    date: Date(),
                    bytes: 90_177_536
                )
            if !self.backups.contains(where: { $0.id == record.id }) {
                self.backups.insert(record, at: 0)
            }
            self.backupProgressStep = 0
            self.appendLog("Copia creada · \(record.name)", kind: .success)
            self.showToast("Copia creada", style: .success)
        })
    }

    func addRepository(_ repository: RepositorySource) {
        guard let index = repositories.firstIndex(where: { $0.id == repository.id }) else { return }
        repositories[index].isAdded = true
        appendLog("Repositorio añadido · \(repository.name)", kind: .success)
        showToast("Repositorio añadido (demo)", style: .success)
    }

    // MARK: - Gestalt

    func toggleGestalt(_ setting: GestaltSetting) {
        guard let index = gestaltSettings.firstIndex(where: { $0.id == setting.id }) else { return }
        gestaltSettings[index].isOn.toggle()
    }

    func saveGestalt() {
        try? environment.gestalt.save(gestaltSettings)
        dismissSheet()
        appendLog("Ajustes Gestalt guardados (demo)", kind: .success)
        showToast("Ajustes guardados", style: .success)
    }

    // MARK: - Actualización

    func checkUpdates() {
        guard !updateChecking else { return }
        updateChecking = true
        showToast("Buscando actualización…")
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.3) { [weak self] in
            guard let self = self else { return }
            if let info = try? self.environment.updates.checkForUpdate() {
                self.updateInfo = info
            }
            self.updateChecking = false
            self.appendLog("Actualización disponible · \(self.updateInfo.latestVersion)", kind: .info)
            self.showToast("Nueva versión disponible", style: .success)
        }
    }

    func installUpdateMock() {
        dismissSheet()
        appendLog("Actualización simulada a \(updateInfo.latestVersion)", kind: .info)
        showToast("Actualización simulada")
    }

    // MARK: - Reset

    func resetDemo() {
        dismissSheet()
        containers = MockData.containers
        patches = MockData.patches
        wallpapers = MockData.wallpapers
        cacheGroups = MockData.cacheGroups
        cacheTotalBytes = cacheGroups.reduce(Int64(0)) { $0 + $1.bytes }
        backups = []
        repositories = MockData.repositories
        gestaltSettings = MockData.gestalt
        logs = MockData.logSeed
        updateInfo = MockData.update
        accessStatus = .ready
        selectedTab = .aim
        selectedContainerID = nil
        selectedFolderID = nil
        busyPatchID = nil
        patchProgress = 0
        patchBusyTitle = ""
        installingWallpaperID = nil
        wallpaperProgress = 0
        cacheScanning = false
        cacheCleaning = false
        cacheProgress = 0
        backupProgressStep = 0
        isLoggedIn = false
        licenseStep = .idle
        licenseKey = ""
        licenseMessage = nil
        isDemoSession = false
        // Free Fire: solo estado en memoria; la caché de outfits no se purga en
        // la demo (no hay cambio de cuenta real).
        resetFFState()
        preferences.demoSession = false
        appendLog("Demo restaurada", kind: .success)
        showToast("Demo restaurada", style: .success)
    }
}

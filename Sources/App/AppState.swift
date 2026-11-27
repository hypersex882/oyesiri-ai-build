import Foundation
import SwiftUI
import UIKit

/// Estado observable de la app (P0: sesión mock, datos mock y UI).
final class AppState: ObservableObject {

    // MARK: - Dependencias y preferencias

    let environment: AppEnvironment
    var preferences = Preferences()

    // MARK: - Sesión y licencia

    @Published var isLoggedIn: Bool = false
    @Published var isDemoSession: Bool = false
    @Published var licenseStep: LicenseStep = .idle
    @Published var licenseKey: String = ""
    @Published var licenseMessage: String?

    // MARK: - Navegación y avisos

    @Published var selectedTab: AppTab = .aim
    @Published var themeMode: ThemeMode
    @Published var language: AppLanguage
    @Published var activeSheet: AppSheet?
    @Published var toast: ToastMessage?

    // MARK: - Datos

    @Published var device: DeviceInfo
    @Published var accessStatus: AccessStatus = .ready
    @Published var containers: [AppContainer]
    @Published var logs: [LogEntry]
    @Published var patches: [PatchProject]
    @Published var patchFilter: PatchFilter = .all
    @Published var wallpapers: [WallpaperPackage]
    @Published var cacheGroups: [CacheGroup]
    @Published var cacheTotalBytes: Int64
    @Published var cacheFreedBytes: Int64 = 0
    @Published var backups: [BackupRecord]
    @Published var repositories: [RepositorySource]
    @Published var gestaltSettings: [GestaltSetting]
    @Published var updateInfo: UpdateInfo

    // MARK: - Estados transitorios (solo memoria)

    @Published var filesLoading: Bool = false
    @Published var selectedContainerID: UUID?
    @Published var selectedFolderID: UUID?
    @Published var busyPatchID: UUID?
    @Published var patchProgress: Double = 0
    @Published var patchBusyTitle: String = ""
    @Published var installingWallpaperID: UUID?
    @Published var wallpaperProgress: Double = 0
    @Published var cacheScanning: Bool = false
    @Published var cacheCleaning: Bool = false
    @Published var cacheProgress: Double = 0
    @Published var backupProgressStep: Int = 0
    @Published var updateChecking: Bool = false

    // MARK: - Inicio

    init(environment: AppEnvironment = .mock) {
        self.environment = environment
        let stored = Preferences()
        self.themeMode = ThemeMode(rawValue: stored.themeRaw) ?? Preferences.defaultTheme
        self.language = AppLanguage(rawValue: stored.languageRaw) ?? Preferences.defaultLanguage
        self.device = MockData.device
        self.containers = (try? environment.containers.loadContainers()) ?? []
        self.logs = MockData.logSeed
        self.patches = (try? environment.patches.loadPatches()) ?? []
        self.wallpapers = (try? environment.wallpapers.loadWallpapers()) ?? []
        let scannedGroups = (try? environment.cleaner.scan()) ?? []
        self.cacheGroups = scannedGroups
        self.backups = (try? environment.backups.loadBackups()) ?? []
        self.repositories = MockData.repositories
        self.gestaltSettings = (try? environment.gestalt.loadSettings()) ?? []
        self.updateInfo = MockData.update
        self.cacheTotalBytes = scannedGroups.reduce(Int64(0)) { $0 + $1.bytes }
        applyLaunchArgumentsForPreviews()
    }

    /// Argumentos de lanzamiento para capturas automaticas en simulador/CI.
    /// -demoSession: entra sin pasar por el login.
    /// -startTab <home|files|patches|wallpapers|settings>: pestana inicial.
    /// -startSheet <logs|search|backup|gestalt|update|diagnostics|about|license|buy>: abre esa hoja.
    /// -appearance <dark|light|system>: fuerza el tema.
    /// -loginState <offline|invalid|expired|verifying>: estado simulado del login.
    private func applyLaunchArgumentsForPreviews() {
        let args = ProcessInfo.processInfo.arguments

        if args.contains("-demoSession") {
            isLoggedIn = true
            isDemoSession = true
            licenseStep = .success
        }

        if let index = args.firstIndex(of: "-startTab"),
           index + 1 < args.count,
           let tab = AppTab(rawValue: args[index + 1]) {
            selectedTab = tab
        }

        if let index = args.firstIndex(of: "-startSheet"), index + 1 < args.count {
            switch args[index + 1] {
            case "logs": activeSheet = .logs
            case "search": activeSheet = .search
            case "backup": activeSheet = .backup
            case "gestalt": activeSheet = .gestalt
            case "update": activeSheet = .update
            case "diagnostics": activeSheet = .diagnostics
            case "about": activeSheet = .about
            case "license": activeSheet = .license
            case "buy": activeSheet = .buy
            default: break
            }
        }

        if let index = args.firstIndex(of: "-appearance"),
           index + 1 < args.count,
           let mode = ThemeMode(rawValue: args[index + 1]) {
            themeMode = mode
        }

        if let index = args.firstIndex(of: "-language"),
           index + 1 < args.count,
           let language = AppLanguage(rawValue: args[index + 1]) {
            self.language = language
        }

        if let index = args.firstIndex(of: "-loginState"), index + 1 < args.count {
            switch args[index + 1] {
            case "offline": licenseStep = .offline
            case "invalid": licenseStep = .invalid
            case "expired": licenseStep = .expired
            case "verifying": licenseStep = .verifying
            default: break
            }
        }
    }

    // MARK: - Derivados

    var selectedContainer: AppContainer? {
        guard let id = selectedContainerID else { return nil }
        return containers.first(where: { $0.id == id })
    }

    var selectedFolder: AppFolder? {
        guard let container = selectedContainer, let id = selectedFolderID else { return nil }
        return container.folders.first(where: { $0.id == id })
    }

    var filteredPatches: [PatchProject] {
        switch patchFilter {
        case .all: return patches
        case .saved: return patches.filter { $0.status == .saved }
        case .applied: return patches.filter { $0.status == .applied }
        }
    }

    var installedWallpaperCount: Int {
        wallpapers.filter { $0.installed }.count
    }

    var isBusy: Bool {
        busyPatchID != nil || installingWallpaperID != nil || cacheScanning || cacheCleaning
    }

    // MARK: - Navegación y hojas

    func select(tab: AppTab) {
        selectedTab = tab
    }

    func present(_ sheet: AppSheet) {
        activeSheet = sheet
    }

    func dismissSheet() {
        activeSheet = nil
    }

    // MARK: - Avisos y registros

    func showToast(_ text: String, style: ToastStyle = .info) {
        let message = ToastMessage(id: UUID(), text: text, style: style)
        withAnimation(.easeOut(duration: 0.2)) {
            toast = message
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.4) { [weak self] in
            guard let self = self else { return }
            if self.toast?.id == message.id {
                withAnimation(.easeIn(duration: 0.2)) {
                    self.toast = nil
                }
            }
        }
    }

    func appendLog(_ text: String, kind: LogKind = .info) {
        let entry = LogEntry(id: UUID(), text: text, date: Date(), kind: kind)
        logs.insert(entry, at: 0)
        if logs.count > 60 {
            logs = Array(logs.prefix(60))
        }
    }

    func clearLogs() {
        logs = []
        showToast("Registros vaciados")
    }

    // MARK: - Apariencia e idioma

    func setTheme(_ mode: ThemeMode) {
        themeMode = mode
        preferences.themeRaw = mode.rawValue
    }

    func setLanguage(_ value: AppLanguage) {
        language = value
        preferences.languageRaw = value.rawValue
        showToast("Idioma: \(value.title) · textos en español en P0")
    }

    // MARK: - Licencia

    func updateLicenseKey(_ value: String) {
        licenseKey = value
    }

    func submitLicense() {
        guard licenseStep != .verifying else { return }
        let key = licenseKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            licenseStep = .invalid
            licenseMessage = "Escribe una clave de licencia."
            return
        }
        licenseStep = .verifying
        licenseMessage = nil
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) { [weak self] in
            guard let self = self else { return }
            self.evaluateLicense(key: key)
        }
    }

    private func evaluateLicense(key: String) {
        let upper = key.uppercased()
        if upper.contains("OFF") || upper.contains("SIN") {
            licenseStep = .offline
            licenseMessage = "No hemos podido conectar. Revisa tu conexión e inténtalo de nuevo."
            appendLog("Validación fallida · sin conexión", kind: .warning)
            return
        }
        if upper.contains("EXP") {
            licenseStep = .expired
            licenseMessage = "La clave ha caducado. Consigue una nueva para continuar."
            appendLog("Licencia caducada", kind: .warning)
            return
        }
        if upper.contains("MAL") || upper.contains("INV") {
            licenseStep = .invalid
            licenseMessage = "Clave no válida. Revisa los caracteres e inténtalo de nuevo."
            appendLog("Clave no válida", kind: .warning)
            return
        }
        _ = try? environment.license.activate(key: key)
        licenseStep = .success
        licenseMessage = "Acceso concedido. Entrando…"
        appendLog("Licencia validada (simulación local)", kind: .success)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
            self?.finishLogin(demo: false)
        }
    }

    func simulateLicense(_ step: LicenseStep) {
        licenseStep = step
        licenseMessage = nil
        if step == .success {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.7) { [weak self] in
                self?.finishLogin(demo: false)
            }
        }
        if step == .verifying {
            // Estado de prueba: se resuelve solo para no dejar el login bloqueado.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.6) { [weak self] in
                guard let self = self, self.licenseStep == .verifying else { return }
                self.licenseStep = .success
                self.licenseMessage = "Acceso concedido. Entrando…"
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in
                    self?.finishLogin(demo: true)
                }
            }
        }
    }

    func enterDemo() {
        finishLogin(demo: true)
    }

    private func finishLogin(demo: Bool) {
        isDemoSession = demo
        isLoggedIn = true
        licenseStep = .idle
        licenseMessage = nil
        selectedTab = .aim
        preferences.demoSession = demo
        appendLog(demo ? "Sesión de demostración iniciada" : "Acceso concedido con clave", kind: .success)
        showToast(demo ? "Sesión de demostración iniciada" : "Acceso concedido", style: .success)
    }

    func signOut() {
        isLoggedIn = false
        isDemoSession = false
        licenseStep = .idle
        licenseMessage = nil
        licenseKey = ""
        preferences.demoSession = false
        dismissSheet()
        appendLog("Sesión cerrada", kind: .info)
        showToast("Sesión cerrada")
    }

    // MARK: - Acceso al sistema

    func checkAccess() {
        guard accessStatus != .pending else { return }
        accessStatus = .pending
        showToast("Comprobando acceso…")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.9) { [weak self] in
            guard let self = self else { return }
            self.accessStatus = .ready
            self.appendLog("Acceso al sistema comprobado", kind: .success)
            self.showToast("Acceso comprobado · todo listo", style: .success)
        }
    }

    // MARK: - Archivos

    func openContainer(_ container: AppContainer) {
        selectedContainerID = container.id
        selectedFolderID = nil
        filesLoading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self else { return }
            self.filesLoading = false
            self.appendLog("Contenedor abierto · \(container.name)", kind: .info)
        }
    }

    func openFolder(_ folder: AppFolder) {
        selectedFolderID = folder.id
        filesLoading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            guard let self = self else { return }
            self.filesLoading = false
        }
    }

    func closeFolder() {
        selectedFolderID = nil
    }

    func closeContainer() {
        selectedContainerID = nil
        selectedFolderID = nil
    }

    func reloadFiles() {
        filesLoading = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in
            guard let self = self else { return }
            self.filesLoading = false
            self.appendLog("Contenido de Archivos actualizado", kind: .info)
            self.showToast("Contenido actualizado")
        }
    }

    // MARK: - Riesgo (aplicar / restaurar / reset)

    func requestApply(_ patch: PatchProject) {
        present(.risk(RiskRequest(
            id: UUID(),
            title: "Antes de aplicar",
            message: "Aplicar un parche reemplaza archivos de la app de destino. En esta demo solo se simula: no se escribe nada.",
            confirmTitle: "Aplicar de todos modos",
            kind: .applyPatch,
            patchID: patch.id
        )))
    }

    func requestRestore(_ patch: PatchProject) {
        present(.risk(RiskRequest(
            id: UUID(),
            title: "Restaurar originales",
            message: "Se restaurarán los archivos originales guardados de «\(patch.name)». Simulado en esta demo.",
            confirmTitle: "Restaurar",
            kind: .restorePatch,
            patchID: patch.id
        )))
    }

    func requestReset() {
        present(.risk(RiskRequest(
            id: UUID(),
            title: "¿Restaurar la demo?",
            message: "Se borrarán los cambios de la sesión: parches, fondos, backups y registros. Volverás al login.",
            confirmTitle: "Restaurar demo",
            kind: .resetDemo,
            patchID: nil
        )))
    }

    func requestSignOut() {
        present(.risk(RiskRequest(
            id: UUID(),
            title: "¿Cerrar sesión?",
            message: "Volverás al login. Los datos de esta demo se conservan hasta que restaures la demo.",
            confirmTitle: "Cerrar sesión",
            kind: .signOut,
            patchID: nil
        )))
    }

    func confirmRisk(_ request: RiskRequest) {
        dismissSheet()
        switch request.kind {
        case .applyPatch:
            if let id = request.patchID {
                runPatchFlow(patchID: id, applying: true)
            }
        case .restorePatch:
            if let id = request.patchID {
                runPatchFlow(patchID: id, applying: false)
            }
        case .resetDemo:
            resetDemo()
        case .signOut:
            signOut()
        }
    }
}

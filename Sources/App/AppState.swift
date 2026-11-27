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
    @Published var remoteSession: RemoteSession?
    @Published var studioSessionAvailable: Bool = false
    @Published var loginError: String?
    @Published var aimSync: RemoteSyncState = .idle
    @Published var holoSync: RemoteSyncState = .idle
    @Published var securityWarning: String?
    @Published var activationState: ActivationState = .inactive
    @Published var voiceEnabled: Bool = false
    @Published var selectedAim: AimType = .cabeza
    @Published var selectedHoloArt: HoloArt = .verde
    @Published var selectedHoloGame: HoloGame = .normal

    /// Control de comandos de voz («activar» / «desactivar»).
    let speech = SpeechCommandController()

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
        restoreRemoteSession()
    }

    /// Restaura la sesión guardada en Keychain y la revalida en segundo plano.
    private func restoreRemoteSession() {
        securityWarning = SecurityGuard.blockReason
        guard !isDemoSession else { return }
        guard let stored = SessionStore.shared.load() else { return }
        guard !stored.isExpired else {
            SessionStore.shared.clear()
            return
        }
        remoteSession = stored
        studioSessionAvailable = stored.studioAvailable
        isLoggedIn = true
        isDemoSession = false
        licenseStep = .success
        guard stored.studioAvailable else { return }
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let refreshed = try await AuthService.shared.refresh(session: stored)
                self.remoteSession = refreshed
                self.studioSessionAvailable = refreshed.studioAvailable
            } catch let error as RemoteError {
                if error.code == .unauthorized {
                    self.studioSessionAvailable = false
                }
            } catch {
                // Sin conexión: se mantiene la sesión hasta que caduque.
            }
        }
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
            // Solo para capturas de CI: no existe un botón de demo en la app.
            let now = Date().timeIntervalSince1970
            remoteSession = RemoteSession(
                sessionToken: "qa", deviceToken: "qa", csrf: "qa", role: "user",
                owner: false, name: "Cliente Estudio IPA",
                license: RemoteLicense(
                    plan: "Private External", note: "Cliente Estudio IPA",
                    expiresAt: now + 30 * 86400, keyMasked: "Hyp-••••••••C63A"
                ),
                expiresAt: now + 7 * 86400, sessionId: "qa",
                savedAt: now, studioAvailable: false
            )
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
        showToast("Idioma: \(value.title)")
    }

    // MARK: - Licencia

    func updateLicenseKey(_ value: String) {
        licenseKey = value
    }

    func submitLicense() {
        guard licenseStep != .verifying else { return }
        loginError = nil
        licenseMessage = nil
        if let securityWarning {
            loginError = securityWarning
            return
        }
        let key = licenseKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            loginError = "Escribe tu clave de licencia."
            return
        }
        guard RemoteConfig.isValidLicenseFormat(key) else {
            licenseStep = .invalid
            loginError = "Formato de clave no válido. Debe ser Hyp- seguido de 16 caracteres."
            return
        }
        licenseStep = .verifying
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let verified = try await LicenseValidator.shared.validate(key: key)
                let license = RemoteLicense(
                    plan: verified.plan,
                    note: "Cliente Estudio IPA",
                    expiresAt: verified.expiresAt,
                    keyMasked: RemoteConfig.maskLicenseKey(key),
                    activatedAt: verified.activatedAt,
                    durationDays: verified.durationDays
                )
                var session = RemoteSession(
                    sessionToken: "license",
                    deviceToken: "",
                    csrf: "",
                    role: "user",
                    owner: false,
                    name: "Cliente Estudio IPA",
                    license: license,
                    expiresAt: verified.expiresAt,
                    sessionId: "",
                    savedAt: Date().timeIntervalSince1970,
                    studioAvailable: false
                )
                // Sesión del Estudio para AIM/Holo (si el servidor la concede).
                if let studio = try? await AuthService.shared.login(key: key) {
                    session.sessionToken = studio.sessionToken
                    session.deviceToken = studio.deviceToken
                    session.csrf = studio.csrf
                    session.role = studio.role
                    session.owner = studio.owner
                    session.name = studio.name
                    session.sessionId = studio.sessionId
                    session.expiresAt = studio.expiresAt
                    session.studioAvailable = true
                }
                SessionStore.shared.save(session)
                self.remoteSession = session
                self.studioSessionAvailable = session.studioAvailable
                self.licenseStep = .success
                self.licenseMessage = "Licencia verificada. Entrando…"
                self.appendLog("Licencia validada en el servidor", kind: .success)
                try? await Task.sleep(nanoseconds: 300_000_000)
                self.finishLogin()
            } catch let failure as LicenseValidator.Failure {
                self.applyLicenseFailure(failure)
            } catch {
                self.licenseStep = .offline
                self.loginError = "No se pudo validar la licencia. Revisa tu conexión."
            }
        }
    }

    private func applyLicenseFailure(_ failure: LicenseValidator.Failure) {
        loginError = failure.errorDescription
        switch failure {
        case .invalidKey, .notFound, .otherDevice, .udidInvalid, .ipaMismatch:
            licenseStep = .invalid
        case .expired, .revoked, .paused, .banned:
            licenseStep = .expired
        case .network, .rateLimited, .maintenance, .udidRequired, .server:
            licenseStep = .offline
        }
        appendLog("Validación rechazada", kind: .warning)
    }

    private func finishLogin() {
        isDemoSession = false
        isLoggedIn = true
        licenseStep = .idle
        licenseMessage = nil
        loginError = nil
        selectedTab = .aim
        preferences.demoSession = false
        appendLog("Acceso concedido · servidor verificado", kind: .success)
        showToast("Acceso concedido", style: .success)
    }

    func signOut() {
        let current = remoteSession
        remoteSession = nil
        studioSessionAvailable = false
        isLoggedIn = false
        isDemoSession = false
        licenseStep = .idle
        licenseMessage = nil
        loginError = nil
        licenseKey = ""
        preferences.demoSession = false
        aimSync = .idle
        holoSync = .idle
        SessionStore.shared.clear()
        dismissSheet()
        appendLog("Sesión cerrada", kind: .info)
        Task { await AuthService.shared.logout(session: current) }
    }

    // MARK: - Acciones remotas (AIM / HOLO)

    func applyAimRemote(_ aim: AimType) {
        guard !isDemoSession, studioSessionAvailable, let session = remoteSession else { return }
        aimSync = .syncing
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let outcome = try await RemoteControlService.shared.applyAim(
                    aim: aim.rawValue,
                    session: session
                )
                self.aimSync = .applied
                self.appendLog("AIM \(outcome.title) sincronizado en el servidor", kind: .success)
            } catch let error as RemoteError {
                self.aimSync = .failed(error.message)
                if error.code == .unauthorized {
                    self.signOut()
                }
            } catch {
                self.aimSync = .failed("No se pudo sincronizar con el servidor.")
            }
        }
    }

    func applyHoloRemote(art: HoloArt, game: HoloGame) {
        guard !isDemoSession, studioSessionAvailable, let session = remoteSession else { return }
        holoSync = .syncing
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let outcome = try await RemoteControlService.shared.applyHolo(
                    art: art,
                    game: game,
                    session: session
                )
                self.holoSync = .applied
                self.appendLog("HOLO \(outcome.title) sincronizado en el servidor", kind: .success)
            } catch let error as RemoteError {
                self.holoSync = .failed(error.message)
                if error.code == .unauthorized {
                    self.signOut()
                }
            } catch {
                self.holoSync = .failed("No se pudo sincronizar con el servidor.")
            }
        }
    }

    // MARK: - Activación (Fase 1: preparación en servidor)

    func activatePatches() {
        guard !activationState.isBusy else { return }
        guard !isDemoSession, studioSessionAvailable, let session = remoteSession else {
            activationState = .failed(
                "No hay sesión del Estudio. Vuelve a validar tu licencia para activar."
            )
            return
        }
        guard remoteSession?.license?.isActive != false else {
            activationState = .failed("La licencia ha caducado. Renueva tu clave.")
            return
        }
        activationState = .preparing
        Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                _ = try await RemoteControlService.shared.applyAim(
                    aim: self.selectedAim.rawValue,
                    session: session
                )
                _ = try await RemoteControlService.shared.applyHolo(
                    art: self.selectedHoloArt,
                    game: self.selectedHoloGame,
                    session: session
                )
                self.activationState = .ready
                self.appendLog("Parches preparados en el servidor", kind: .success)
                self.showToast("Preparado en el servidor", style: .success)
            } catch let error as RemoteError {
                self.activationState = .failed(error.message)
                if error.code == .unauthorized {
                    self.studioSessionAvailable = false
                }
            } catch {
                self.activationState = .failed("No se pudo preparar la configuración en el servidor.")
            }
        }
    }

    func deactivatePatches() {
        guard !activationState.isBusy else { return }
        activationState = .deactivating
        Task { @MainActor [weak self] in
            guard let self else { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
            self.activationState = .inactive
            self.appendLog("Modo original restaurado", kind: .info)
            self.showToast("Desactivado · juego original", style: .info)
        }
    }

    // MARK: - Comandos de voz

    func toggleVoiceCommands() {
        if voiceEnabled {
            speech.stop()
            voiceEnabled = false
            return
        }
        Task { @MainActor [weak self] in
            guard let self else { return }
            let granted = await self.speech.requestPermissions()
            guard granted else {
                self.showToast("Permiso de micrófono o voz denegado", style: .error)
                return
            }
            self.voiceEnabled = true
            self.speech.start { [weak self] command in
                Task { @MainActor in
                    self?.handleVoiceCommand(command)
                }
            }
            self.appendLog("Comandos de voz activados", kind: .info)
        }
    }

    private func handleVoiceCommand(_ command: VoiceCommand) {
        switch command {
        case .activate:
            showToast("Voz: activar", style: .info)
            activatePatches()
        case .deactivate:
            showToast("Voz: desactivar", style: .info)
            deactivatePatches()
        }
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

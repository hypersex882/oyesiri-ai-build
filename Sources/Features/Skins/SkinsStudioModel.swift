import Foundation
import SwiftUI

/// Estado del estudio de Skins: descarga del motor, catálogo, selección,
/// generación del export e inyección en el contenedor de Free Fire.
///
/// La vista (`SkinsView`) solo lee `@Published` y llama a los métodos; toda la
/// coordinación con `SkinWebEngine`/`SkinInjector` ocurre aquí.
@MainActor
final class SkinsStudioModel: ObservableObject {

    // MARK: - Fases

    enum Phase: Equatable {
        case idle
        case preparing(String)
        case ready
        case generating
        case injecting
        case success(String)
        case failure(String)

        var isBusy: Bool {
            switch self {
            case .preparing, .generating, .injecting:
                return true
            case .idle, .ready, .success, .failure:
                return false
            }
        }

        var isReady: Bool {
            if case .ready = self { return true }
            return false
        }

        var failureMessage: String? {
            if case .failure(let message) = self { return message }
            return nil
        }
    }

    // MARK: - Estado observable

    @Published private(set) var snapshot: SkinCatalogSnapshot?
    @Published private(set) var selection: [String: Int] = [:]
    @Published private(set) var version: SkinGameVersion = .normal
    @Published private(set) var phase: Phase = .idle
    @Published private(set) var progress: Double = 0
    @Published private(set) var statusText: String = "El motor de Skins se prepara al abrir la pestaña."
    @Published private(set) var errorText: String?
    @Published private(set) var prepared = false
    /// Campo del catálogo que se está mostrando en el picker.
    @Published var selectedField: String = "hair"

    private var working = false

    private enum Keys {
        static let selection = "jarvis.skin.studio.selection.v1"
        static let version = "jarvis.skin.studio.version.v1"
    }

    // MARK: - Inicio

    init() {
        let storedVersion = UserDefaults.standard.string(forKey: Keys.version) ?? ""
        self.version = SkinGameVersion(rawValue: storedVersion) ?? .normal
        self.selection = Self.loadSelection()
    }

    // MARK: - Derivados para la vista

    var isBusy: Bool { phase.isBusy || working }

    var versionTitle: String {
        version == .normal ? "Free Fire" : "Free Fire MAX"
    }

    var cacheInfoText: String {
        if SkinAssets.isCached() {
            return "Assets en caché · \(Formatting.bytes(SkinAssets.cachedBytes))"
        }
        return "La primera vez descarga los assets del motor (~63 MB)."
    }

    var categories: [SkinCatalogCategory] {
        snapshot?.categories ?? []
    }

    // MARK: - Diagnóstico de la preview 3D

    /// `true` si el motor cargó pero el canvas 3D no está dibujando.
    var previewNeedsReload: Bool {
        prepared && SkinWebEngine.shared.previewDraws == false
    }

    var previewDiagnostic: String? {
        guard previewNeedsReload else { return nil }
        let detail = SkinWebEngine.shared.previewDetail
        return detail.isEmpty ? "La preview 3D no está dibujando el personaje." : "Diagnóstico: \(detail)"
    }

    /// Vuelve a cargar la página del motor y reintenta el preview.
    func reloadPreview() {
        Task { [weak self] in
            await SkinWebEngine.shared.reloadPreview()
            guard let self else { return }
            if SkinWebEngine.shared.previewDraws == false {
                self.errorText = self.previewDiagnostic
            } else {
                self.errorText = nil
            }
        }
    }

    func category(field: String) -> SkinCatalogCategory? {
        snapshot?.category(field: field)
    }

    func availableItems(for category: SkinCatalogCategory) -> [SkinEngineItem] {
        category.availableItems(for: version)
    }

    func selectedItem(in category: SkinCatalogCategory) -> SkinEngineItem? {
        guard let index = selection[category.field] else { return nil }
        return category.item(globalIndex: index)
    }

    /// Cambios respecto a la selección por defecto (para el resumen del preview).
    var changedSelectionSummary: [(title: String, value: String)] {
        guard let snapshot else { return [] }
        let defaults = snapshot.defaultSelection(for: version)
        var rows: [(String, String)] = []
        for category in snapshot.categories {
            guard let item = selectedItem(in: category) else { continue }
            let isDefault = (defaults[category.field] == item.globalIndex) || item.isDefault
            if !isDefault {
                rows.append((category.title, item.displayName))
            }
        }
        return rows
    }

    // MARK: - Preparación del motor

    /// Descarga (si hace falta) y arranca el motor. Es idempotente: si ya está
    /// listo, solo vuelve a poner la fase en `.ready`.
    func prepare() {
        guard !working else { return }
        if prepared, snapshot != nil {
            if SkinWebEngine.shared.isReady {
                phase = .ready
                return
            }
            // El proceso web se pudo cerrar: hay que volver a arrancarlo.
            prepared = false
            snapshot = nil
        }
        working = true
        errorText = nil
        progress = 0
        statusText = "Preparando el motor de Skins…"
        phase = .preparing(statusText)
        Task { [weak self] in
            await self?.runPrepare()
        }
    }

    private func runPrepare() async {
        do {
            if !SkinAssets.isCached() {
                statusText = "Descargando assets de Skins…"
                phase = .preparing(statusText)
                try await SkinAssets.ensureDownloaded { [weak self] value in
                    Task { @MainActor in
                        guard let self else { return }
                        self.progress = 0.40 * value
                        self.statusText = "Descargando assets de Skins… \(Formatting.percent(value))"
                        self.phase = .preparing(self.statusText)
                    }
                }
            }
            progress = max(progress, 0.40)
            statusText = "Cargando preview 3D…"
            phase = .preparing(statusText)
            try await SkinWebEngine.shared.ensureReady { [weak self] value in
                Task { @MainActor in
                    guard let self else { return }
                    let clamped = min(max(value, 0), 1)
                    self.progress = 0.40 + 0.50 * clamped
                    self.statusText = "Cargando preview 3D… \(Formatting.percent(clamped))"
                    self.phase = .preparing(self.statusText)
                }
            }
            statusText = "Leyendo el catálogo real…"
            phase = .preparing(statusText)
            let json = try await SkinWebEngine.shared.loadCatalogJSON()
            let loaded = try SkinCatalogRuntime.makeSnapshot(json: json)

            let stored = Self.loadSelection()
            var merged = stored.isEmpty
                ? loaded.defaultSelection(for: version)
                : loaded.adjustedSelection(stored, for: version)
            if merged.isEmpty {
                merged = loaded.defaultSelection(for: version)
            }

            snapshot = loaded
            selection = merged
            persistSelection()
            prepared = true
            progress = 1
            statusText = "Motor listo · \(loaded.categories.count) categorías · \(loaded.categories.reduce(0) { $0 + $1.items.count }) opciones."
            phase = .ready
            SkinWebEngine.shared.setSelection(merged, version: version)
        } catch {
            let message = Self.displayMessage(for: error)
            errorText = message
            statusText = message
            phase = .failure(message)
        }
        working = false
    }

    /// Reintenta desde cero tras un fallo del preview/descarga.
    func retry() {
        guard !working else { return }
        SkinWebEngine.shared.shutdown()
        prepared = false
        snapshot = nil
        errorText = nil
        progress = 0
        phase = .idle
        prepare()
    }

    // MARK: - Selección

    func open(field: String) {
        selectedField = field
    }

    func select(field: String, globalIndex: Int) {
        guard let category = category(field: field),
              let item = category.item(globalIndex: globalIndex) else {
            return
        }
        guard item.isAvailable(for: version) else { return }
        selection[field] = globalIndex
        persistSelection()
        if prepared {
            SkinWebEngine.shared.setSelection(selection, version: version)
        }
    }

    func setVersion(_ value: SkinGameVersion) {
        guard value != version else { return }
        version = value
        UserDefaults.standard.set(value.rawValue, forKey: Keys.version)
        if let snapshot {
            let adjusted = snapshot.adjustedSelection(selection, for: value)
            selection = adjusted
            persistSelection()
        }
        if prepared {
            SkinWebEngine.shared.setSelection(selection, version: value)
        }
    }

    func resetSelection() {
        guard let snapshot else { return }
        selection = snapshot.defaultSelection(for: version)
        persistSelection()
        if prepared {
            SkinWebEngine.shared.setSelection(selection, version: version)
        }
    }

    // MARK: - Generar e inyectar

    func generateAndInject() {
        guard prepared, snapshot != nil, !working else { return }
        if let blocker = SkinInjector.blockers(version: version) {
            errorText = blocker
            statusText = blocker
            phase = .failure(blocker)
            return
        }
        working = true
        errorText = nil
        progress = 0.05
        statusText = "Generando tu skin…"
        phase = .generating
        let selectionSnapshot = selection
        let versionSnapshot = version
        Task { [weak self] in
            await self?.runGenerate(selection: selectionSnapshot, version: versionSnapshot)
        }
    }

    private func runGenerate(selection requested: [String: Int], version target: SkinGameVersion) async {
        do {
            let files = try await SkinWebEngine.shared.generate(selection: requested, version: target)
            let injectable = files.filter { $0.path.hasPrefix("Documents/") }
            guard !injectable.isEmpty else {
                throw SkinInjectionFlowError.noFiles
            }

            statusText = "Inyectando en el juego…"
            phase = .injecting
            progress = 0.65
            let written = try await Task.detached(priority: .userInitiated) { [weak self] () throws -> Int in
                try SkinInjector.inject(files: injectable, version: target) { value in
                    let clamped = min(max(value, 0), 1)
                    Task { @MainActor in
                        self?.progress = 0.65 + 0.35 * clamped
                    }
                }
            }.value

            progress = 1
            let gameName = target == .normal ? "Free Fire" : "Free Fire MAX"
            let text: String
            if written > 0 {
                let noun = written == 1 ? "archivo" : "archivos"
                text = "Skin inyectado correctamente (\(written) \(noun)). Abre \(gameName) para verlo."
            } else {
                text = "El motor no escribió ningún archivo. Vuelve a intentarlo."
            }
            statusText = text
            phase = .success(text)
        } catch {
            let message = Self.displayMessage(for: error)
            errorText = message
            statusText = message
            phase = .failure(message)
        }
        working = false
    }

    // MARK: - Persistencia

    private static func loadSelection() -> [String: Int] {
        guard let data = UserDefaults.standard.data(forKey: Keys.selection),
              let decoded = try? JSONDecoder().decode([String: Int].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func persistSelection() {
        guard let data = try? JSONEncoder().encode(selection) else { return }
        UserDefaults.standard.set(data, forKey: Keys.selection)
    }

    // MARK: - Mensajes

    private static func displayMessage(for error: Error) -> String {
        if let localized = error as? LocalizedError,
           let description = localized.errorDescription,
           !description.isEmpty {
            return description
        }
        let description = error.localizedDescription
        return description.isEmpty
            ? "Ocurrió un error inesperado en el estudio de Skins."
            : description
    }
}

/// Error interno del flujo de generación (ZIP sin archivos inyectables).
private enum SkinInjectionFlowError: LocalizedError {
    case noFiles

    var errorDescription: String? {
        switch self {
        case .noFiles:
            return "El motor generó un ZIP sin archivos para inyectar."
        }
    }
}
